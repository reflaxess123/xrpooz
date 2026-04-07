@echo off
setlocal EnableExtensions EnableDelayedExpansion

REM ============================================================
REM  start-xray.bat — поднимает xray TUN VPN
REM ============================================================

REM --- self-elevation: если запущен не от админа, перезапуск через UAC ---
net session >nul 2>&1
if errorlevel 1 (
    echo Need admin rights, requesting elevation...
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)

cd /d "%~dp0"

REM --- проверка что xray.exe и wintun.dll на месте ---
if not exist "xray.exe" (
    echo [ERROR] xray.exe not found in %~dp0
    pause
    exit /b 1
)
if not exist "wintun.dll" (
    echo [ERROR] wintun.dll not found in %~dp0
    pause
    exit /b 1
)
if not exist "config.json" (
    echo [ERROR] config.json not found in %~dp0
    pause
    exit /b 1
)

REM --- предупреждение про sing-box ---
powershell -NoProfile -Command "if (Get-NetAdapter -Name 'sing-tun' -ErrorAction SilentlyContinue) { exit 1 } else { exit 0 }"
if errorlevel 1 (
    echo [WARN] sing-box TUN adapter is active. Stopping sing-box first...
    taskkill /F /IM sing-box.exe >nul 2>&1
    timeout /t 2 /nobreak >nul
)

REM --- проверка что xray уже не запущен ---
tasklist /FI "IMAGENAME eq xray.exe" 2>nul | find /I "xray.exe" >nul
if not errorlevel 1 (
    echo [WARN] xray.exe is already running. Stopping it first...
    taskkill /F /IM xray.exe >nul 2>&1
    timeout /t 2 /nobreak >nul
)

REM --- путь к geo-файлам (та же папка где xray.exe) ---
set "XRAY_DIR=%~dp0"
if "!XRAY_DIR:~-1!"=="\" set "XRAY_DIR=!XRAY_DIR:~0,-1!"
set "XRAY_LOCATION_ASSET=!XRAY_DIR!"
echo [INFO] XRAY_LOCATION_ASSET=!XRAY_LOCATION_ASSET!

REM --- проверка наличия geo-файлов ---
if not exist "!XRAY_DIR!\geoip.dat" (
    echo [ERROR] geoip.dat not found in !XRAY_DIR!
    echo [ERROR] Run update-rules.bat first to download geo files.
    pause
    exit /b 1
)
if not exist "!XRAY_DIR!\geosite.dat" (
    echo [ERROR] geosite.dat not found in !XRAY_DIR!
    echo [ERROR] Run update-rules.bat first to download geo files.
    pause
    exit /b 1
)

REM --- запуск xray в фоне без окна ---
REM env XRAY_LOCATION_ASSET наследуется от родителя автоматически
REM логи пишутся в xray-error.log и xray-access.log
echo [INFO] Starting xray.exe in background...
powershell -NoProfile -WindowStyle Hidden -Command "Start-Process -FilePath '%~dp0xray.exe' -ArgumentList 'run','-c','%~dp0config.json' -WorkingDirectory '%~dp0' -WindowStyle Hidden"

REM --- ждём появления адаптера xray0 ---
echo [INFO] Waiting for xray0 adapter to appear...
set /a TRIES=0
:WAIT_LOOP
timeout /t 1 /nobreak >nul
set /a TRIES+=1
powershell -NoProfile -Command "if (Get-NetAdapter -Name 'xray0' -ErrorAction SilentlyContinue) { exit 0 } else { exit 1 }"
if errorlevel 1 (
    if !TRIES! GEQ 15 (
        echo [ERROR] xray0 adapter did not appear in 15 seconds. Check xray window for errors.
        pause
        exit /b 1
    )
    goto WAIT_LOOP
)
echo [OK] xray0 adapter is up.

REM --- получаем ifIndex адаптера xray0 ---
for /f "tokens=*" %%i in ('powershell -NoProfile -Command "(Get-NetAdapter -Name 'xray0').ifIndex"') do set XRAY_IFI=%%i
echo [INFO] xray0 ifIndex = !XRAY_IFI!
echo !XRAY_IFI! > "%~dp0xray-ifindex.tmp"

REM --- назначаем IP-адрес TUN-адаптеру ---
echo [INFO] Setting IP 198.18.0.1/30 on xray0...
netsh interface ip set address name="xray0" static 198.18.0.1 255.255.255.252 >nul
netsh interface ipv4 set interface "xray0" mtu=1500 >nul

REM --- добавляем дефолтный маршрут через xray0 (metric 1, перебивает шлюз) ---
echo [INFO] Adding default route via xray0...
route add 0.0.0.0 mask 0.0.0.0 0.0.0.0 if !XRAY_IFI! metric 1

REM --- очищаем DNS-кэш Windows чтобы новые правила DNS заработали сразу ---
ipconfig /flushdns >nul

echo.
echo ============================================================
echo  XRAY VPN IS UP
echo  Adapter: xray0  (ifIndex !XRAY_IFI!)
echo  Logs: xray-error.log / xray-access.log
echo  To stop: run stop-xray.bat
echo ============================================================
echo.
timeout /t 3 /nobreak >nul
exit /b 0
