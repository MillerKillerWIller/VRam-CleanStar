::[Bat To Exe Converter]
::
::YAwzoRdxOk+EWAjk
::fBw5plQjdCiDJHKttHIiJxFRRxCHAEe1BbQQqNjp4OCCqVkhd+46eZ2b7KaPLdwl+ETpVpoo12gUkcgDbA==
::YAwzuBVtJxjWCl3EqQJgSA==
::ZR4luwNxJguZRRnk
::Yhs/ulQjdF+5
::cxAkpRVqdFKZSjk=
::cBs/ulQjdF+5
::ZR41oxFsdFKZSDk=
::eBoioBt6dFKZSTk=
::cRo6pxp7LAbNWATEpCI=
::egkzugNsPRvcWATEpCI=
::dAsiuh18IRvcCxnZtBJQ
::cRYluBh/LU+EWAnk
::YxY4rhs+aU+JeA==
::cxY6rQJ7JhzQF1fEqQJQ
::ZQ05rAF9IBncCkqN+0xwdVs0
::ZQ05rAF9IAHYFVzEqQJQ
::eg0/rx1wNQPfEVWB+kM9LVsJDGQ=
::fBEirQZwNQPfEVWB+kM9LVsJDGQ=
::cRolqwZ3JBvQF1fEqQJQ
::dhA7uBVwLU+EWDk=
::YQ03rBFzNR3SWATElA==
::dhAmsQZ3MwfNWATElA==
::ZQ0/vhVqMQ3MEVWAtB9wSA==
::Zg8zqx1/OA3MEVWAtB9wSA==
::dhA7pRFwIByZRRnk
::Zh4grVQjdCiDJHKttHIiJxFRRxCHAEe1BbQQqNjp4OCCqVkhd+46eZ2b7KaPLdwl2GTJOLUh03tUq98NHlZ0dwauIyI9p2cMs3yAVw==
::YB416Ek+ZW8=
::
::
::978f952a14a936cc963da21a135fa983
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
