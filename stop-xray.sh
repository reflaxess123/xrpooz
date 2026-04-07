#!/usr/bin/env bash
# stop-xray.sh — linux/macos: останавливает xray TUN VPN
set -e

if [[ $EUID -ne 0 ]]; then
    echo "Need root. Run: sudo $0"
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

OS="$(uname -s)"
if [[ "$OS" == "Linux" ]]; then
    TUN_NAME="xray0"
elif [[ "$OS" == "Darwin" ]]; then
    TUN_NAME="utun9"
fi

# удаляем маршрут
if [[ "$OS" == "Linux" ]]; then
    ip route del default dev "$TUN_NAME" 2>/dev/null || true
elif [[ "$OS" == "Darwin" ]]; then
    route delete -net 0.0.0.0/0 -interface "$TUN_NAME" 2>/dev/null || true
fi

# убиваем xray
if [[ -f xray.pid ]]; then
    PID=$(cat xray.pid)
    kill "$PID" 2>/dev/null || true
    rm -f xray.pid
fi
pkill -f "./xray run -c config.json" 2>/dev/null || true

echo "============================================================"
echo " XRAY VPN IS DOWN"
echo "============================================================"
