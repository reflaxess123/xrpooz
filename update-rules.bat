@echo off
setlocal EnableExtensions EnableDelayedExpansion

REM ============================================================
REM  update-rules.bat — обновляет geo-файлы для xray
REM  source: github.com/runetfreedom/russia-v2ray-rules-dat (release branch)
REM
REM  Кладёт в корень папки где лежит этот bat (D:\repos\xray-core\):
REM    geoip.dat, geosite.dat, *.sha256sum
REM ============================================================

set "TARGET_DIR=%~dp0"
if "!TARGET_DIR:~-1!"=="\" set "TARGET_DIR=!TARGET_DIR:~0,-1!"
set "TMP_DIR=%TEMP%\rrules-update-%RANDOM%"
set "REPO_URL=https://github.com/runetfreedom/russia-v2ray-rules-dat"
set "BRANCH=release"

echo [INFO] Target: %TARGET_DIR%

REM --- проверка git ---
where git >nul 2>&1
if errorlevel 1 (
    echo [ERROR] git not found in PATH. Install Git for Windows: https://git-scm.com/
    pause
    exit /b 1
)

REM --- сохраняем старые хеши для diff ---
set "OLD_GEOIP="
set "OLD_GEOSITE="
if exist "%TARGET_DIR%\geoip.dat.sha256sum" (
    for /f "tokens=1" %%a in ('type "%TARGET_DIR%\geoip.dat.sha256sum"') do set "OLD_GEOIP=%%a"
)
if exist "%TARGET_DIR%\geosite.dat.sha256sum" (
    for /f "tokens=1" %%a in ('type "%TARGET_DIR%\geosite.dat.sha256sum"') do set "OLD_GEOSITE=%%a"
)

REM --- shallow clone в temp ---
echo [INFO] Cloning %BRANCH% branch to temp...
git clone --depth 1 --branch %BRANCH% --single-branch --quiet "%REPO_URL%" "%TMP_DIR%"
if errorlevel 1 (
    echo [ERROR] git clone failed
    if exist "%TMP_DIR%" rmdir /S /Q "%TMP_DIR%"
    pause
    exit /b 1
)

REM --- получаем дату/hash коммита из temp ---
set "COMMIT_HASH="
set "COMMIT_DATE="
pushd "%TMP_DIR%" >nul
for /f "tokens=*" %%i in ('git log -1 --format^=%%h') do set "COMMIT_HASH=%%i"
for /f "tokens=*" %%i in ('git log -1 --format^=%%ci') do set "COMMIT_DATE=%%i"
popd >nul

REM --- копируем xray .dat файлы и checksum'ы в корень ---
echo [INFO] Updating xray geo files in %TARGET_DIR%...
copy /Y "%TMP_DIR%\geoip.dat"             "%TARGET_DIR%\geoip.dat"             >nul
copy /Y "%TMP_DIR%\geoip.dat.sha256sum"   "%TARGET_DIR%\geoip.dat.sha256sum"   >nul
copy /Y "%TMP_DIR%\geosite.dat"           "%TARGET_DIR%\geosite.dat"           >nul
copy /Y "%TMP_DIR%\geosite.dat.sha256sum" "%TARGET_DIR%\geosite.dat.sha256sum" >nul

REM --- читаем новые хеши ---
set "NEW_GEOIP="
set "NEW_GEOSITE="
for /f "tokens=1" %%a in ('type "%TARGET_DIR%\geoip.dat.sha256sum"') do set "NEW_GEOIP=%%a"
for /f "tokens=1" %%a in ('type "%TARGET_DIR%\geosite.dat.sha256sum"') do set "NEW_GEOSITE=%%a"

REM --- чистим temp ---
rmdir /S /Q "%TMP_DIR%" 2>nul

echo.
echo ============================================================
echo  RULES UPDATED
echo ============================================================
echo  Last commit:  %COMMIT_HASH%  ^(%COMMIT_DATE%^)
echo.
if "!OLD_GEOIP!"=="!NEW_GEOIP!" (
    echo  geoip.dat:    no change
) else (
    echo  geoip.dat:    UPDATED
    echo                old: !OLD_GEOIP!
    echo                new: !NEW_GEOIP!
)
if "!OLD_GEOSITE!"=="!NEW_GEOSITE!" (
    echo  geosite.dat:  no change
) else (
    echo  geosite.dat:  UPDATED
    echo                old: !OLD_GEOSITE!
    echo                new: !NEW_GEOSITE!
)
echo ============================================================
echo.
echo  Note: restart xray ^(stop-xray.bat then start-xray.bat^).
echo.
ping -n 5 127.0.0.1 >nul
exit /b 0
