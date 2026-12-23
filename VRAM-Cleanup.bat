@echo off
setlocal

set "SCRIPT=%~dp0VRAM-Cleanup.ps1"
if not exist "%SCRIPT%" (
    echo Fehler: VRAM-Cleanup.ps1 wurde im gleichen Ordner nicht gefunden.
    pause
    exit /b 1
)

powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%" -MinMB 150
set "RC=%ERRORLEVEL%"

echo.
if not "%RC%"=="0" echo Das Skript wurde mit Fehlercode %RC% beendet.
pause
exit /b %RC%
