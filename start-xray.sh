#!/usr/bin/env bash
# start-xray.sh — linux/macos: поднимает xray TUN VPN
set -e

if [[ $EUID -ne 0 ]]; then
    echo "Need root. Run: sudo $0"
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# путь к geo-файлам — поправь под свою машину
export XRAY_LOCATION_ASSET="$SCRIPT_DIR/assets"

# проверка файлов
[[ -f ./xray ]] || { echo "[ERROR] xray binary not found"; exit 1; }
[[ -f ./config.json ]] || { echo "[ERROR] config.json not found"; exit 1; }
[[ -f "$XRAY_LOCATION_ASSET/geoip.dat" ]] || { echo "[ERROR] geoip.dat not in $XRAY_LOCATION_ASSET"; exit 1; }

# убить если уже запущен
pkill -f "./xray run -c config.json" 2>/dev/null || true
sleep 1

# запуск в фоне
echo "[INFO] Starting xray..."
nohup ./xray run -c config.json > /dev/null 2>&1 &
XRAY_PID=$!
echo $XRAY_PID > xray.pid
echo "[INFO] xray PID: $XRAY_PID"

# определяем имя TUN-интерфейса
OS="$(uname -s)"
if [[ "$OS" == "Linux" ]]; then
    TUN_NAME="xray0"
elif [[ "$OS" == "Darwin" ]]; then
    TUN_NAME="utun9"
else
    echo "[ERROR] unsupported OS: $OS"
    exit 1
fi

# ждём появления адаптера
echo "[INFO] Waiting for $TUN_NAME..."
for i in {1..15}; do
    if ip link show "$TUN_NAME" &>/dev/null || ifconfig "$TUN_NAME" &>/dev/null; then
        echo "[OK] $TUN_NAME is up"
        break
    fi
    sleep 1
    if [[ $i -eq 15 ]]; then
        echo "[ERROR] $TUN_NAME did not appear"
        kill $XRAY_PID 2>/dev/null || true
        exit 1
    fi
done

# назначаем IP и маршрут
if [[ "$OS" == "Linux" ]]; then
    ip addr add 198.18.0.1/30 dev "$TUN_NAME"
    ip link set "$TUN_NAME" up
    ip route add default dev "$TUN_NAME" metric 1
elif [[ "$OS" == "Darwin" ]]; then
    ifconfig "$TUN_NAME" 198.18.0.1 198.18.0.2 mtu 1500 up
    route add -net 0.0.0.0/0 -interface "$TUN_NAME"
fi

echo "============================================================"
echo " XRAY VPN IS UP   ($OS, $TUN_NAME)"
echo " To stop: sudo ./stop-xray.sh"
echo "============================================================"
