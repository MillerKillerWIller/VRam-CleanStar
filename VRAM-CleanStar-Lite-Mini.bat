@echo off
setlocal EnableExtensions DisableDelayedExpansion
chcp 65001 >nul
title VRAM-CleanStar Lite-Mini

REM ============================================================
REM VRAM-CleanStar Lite-Mini - schlanker Launcher
REM Alle Logik liegt in VRAM-CleanStar-Lite-Mini.ps1.
REM Protect-Regeln (Single Source of Truth) sind direkt in der PS1 eingebettet.
REM ============================================================

set "SELF=%~f0"
set "PS1=%~dp0VRAM-CleanStar-Lite-Mini.ps1"
set "ARGS=%*"

if not exist "%PS1%" (
    echo Fehler: "%PS1%" wurde nicht gefunden.
    pause
    endlocal & exit /b 1
)

REM --- Admin-Check: ohne Admin per UAC neu starten (Argumente werden uebernommen) ---
fltmc >nul 2>&1
if not errorlevel 1 goto :run

echo Starte mit Administratorrechten (UAC-Abfrage)...
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath 'cmd.exe' -Verb RunAs -ArgumentList '/c', ([char]34 + [char]34 + $env:SELF + [char]34 + ' ' + $env:ARGS + [char]34)"
if not errorlevel 1 (
    endlocal & exit /b 0
)
echo UAC-Start abgebrochen oder fehlgeschlagen - fahre ohne Admin fort.

:run
set "PSEXE=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%PSEXE%" set "PSEXE=powershell.exe"

"%PSEXE%" -NoProfile -ExecutionPolicy Bypass -File "%PS1%" %*
set "RC=%ERRORLEVEL%"

echo.
echo Fertig. Exitcode: %RC%
pause
endlocal & exit /b %RC%
