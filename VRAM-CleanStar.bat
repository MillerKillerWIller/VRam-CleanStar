@echo off
setlocal
title VRAM-CleanStar
set "PS1=%~dp0VRAM-CleanStar.ps1"
set "PSEXE=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%PS1%" (
    echo Fehler: VRAM-CleanStar.ps1 wurde nicht gefunden.
    echo Erwartet: "%PS1%"
    pause
    endlocal & exit /b 3
)
if not exist "%PSEXE%" set "PSEXE=powershell.exe"
"%PSEXE%" -NoProfile -ExecutionPolicy Bypass -File "%PS1%" %*
set "RC=%ERRORLEVEL%"
if not "%RC%"=="0" (
    echo.
    echo VRAM-CleanStar wurde mit Exitcode %RC% beendet.
)
echo.
pause
endlocal & exit /b %RC%
