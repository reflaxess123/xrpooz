@echo off
setlocal EnableExtensions EnableDelayedExpansion

REM ============================================================
REM  stop-xray.bat — выключает xray TUN VPN
REM ============================================================

REM --- self-elevation ---
net session >nul 2>&1
if errorlevel 1 (
    echo Need admin rights, requesting elevation...
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)

cd /d "%~dp0"

REM --- получаем ifIndex (или из tmp-файла, или живьём) ---
set XRAY_IFI=
if exist "xray-ifindex.tmp" (
    set /p XRAY_IFI=<xray-ifindex.tmp
)
if "!XRAY_IFI!"=="" (
    for /f "tokens=*" %%i in ('powershell -NoProfile -Command "(Get-NetAdapter -Name 'xray0' -ErrorAction SilentlyContinue).ifIndex"') do set XRAY_IFI=%%i
)

REM --- удаляем маршрут ---
if not "!XRAY_IFI!"=="" (
    echo [INFO] Removing route via xray0 ^(ifIndex !XRAY_IFI!^)...
    route delete 0.0.0.0 mask 0.0.0.0 if !XRAY_IFI! >nul 2>&1
) else (
    echo [WARN] xray0 ifIndex unknown, skipping route delete.
)

REM --- убиваем процесс xray ---
echo [INFO] Killing xray.exe...
taskkill /F /IM xray.exe >nul 2>&1
if errorlevel 1 (
    echo [WARN] xray.exe was not running.
) else (
    echo [OK] xray.exe stopped.
)

REM --- ждём пока wintun отпустит адаптер ---
timeout /t 2 /nobreak >nul

REM --- очистка временного файла ---
if exist "xray-ifindex.tmp" del "xray-ifindex.tmp" >nul 2>&1

REM --- очистка DNS-кэша ---
ipconfig /flushdns >nul

echo.
echo ============================================================
echo  XRAY VPN IS DOWN
echo ============================================================
echo.
timeout /t 2 /nobreak >nul
exit /b 0
