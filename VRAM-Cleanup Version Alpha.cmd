@echo off
setlocal EnableExtensions

set "MIN_MB=150"
set "PROTECT=explorer|dwm|csrss|winlogon|lsass|svchost|audiodg|ctfmon|RadeonSoftware|AMDRSServ|atiesrxx|atieclxx|Taskmgr|conhost|cmd|powershell|WindowsTerminal"

echo Ermittle GPU-Prozessspeicher (Schwellwert: %MIN_MB% MB)...
powershell -NoProfile -Command ^
  "$minBytes = %MIN_MB% * 1MB; " ^
  "$protectRegex = '^(%PROTECT%)(\.exe)?$'; " ^
  "try { " ^
  "  $samples = (Get-Counter '\GPU Process Memory(*)\Local Usage' -ErrorAction Stop).CounterSamples; " ^
  "} catch { " ^
  "  Write-Host 'Counter nicht verfuegbar oder Treiber/OS blockiert Abfrage.' -ForegroundColor Red; exit 2 " ^
  "}; " ^
  "$grouped = $samples | ForEach-Object { " ^
  "  if ($_.InstanceName -match 'pid_(\d+)_') { " ^
  "    $procId = [int]$matches[1]; " ^
  "    $p = Get-Process -Id $procId -ErrorAction SilentlyContinue; " ^
  "    if ($p) { [PSCustomObject]@{ Pid=$procId; Name=$p.ProcessName; Bytes=$_.CookedValue } } " ^
  "  } " ^
  "} | Group-Object Pid | ForEach-Object { " ^
  "  $sum = ($_.Group | Measure-Object Bytes -Sum).Sum; " ^
  "  $first = $_.Group[0]; " ^
  "  [PSCustomObject]@{ Pid=$first.Pid; Name=$first.Name; MB=[math]::Round($sum/1MB,1) } " ^
  "} | Where-Object { $_.MB -ge %MIN_MB% -and ($_.Name -notmatch $protectRegex) } | Sort-Object MB -Descending; " ^
  "if (-not $grouped) { Write-Host 'Keine passenden Prozesse gefunden.'; exit 0 }; " ^
  "$grouped | Format-Table -AutoSize; " ^
  "$grouped | ConvertTo-Csv -NoTypeInformation | Set-Content -Path '%TEMP%\vram_candidates.csv'"

if errorlevel 1 (
  pause
  exit /b 1
)

if not exist "%TEMP%\vram_candidates.csv" (
  pause
  exit /b 0
)

echo.
set /p "CONFIRM=Alle gelisteten Kandidaten beenden? (j/N): "
if /I not "%CONFIRM%"=="j" (
  echo Abgebrochen. Keine Prozesse beendet.
  exit /b 0
)

for /f "skip=1 tokens=1,2 delims=," %%A in ('type "%TEMP%\vram_candidates.csv"') do (
  set "PID_CLEAN=%%~A"
  set "NAME_CLEAN=%%~B"
  echo Beende !NAME_CLEAN! (PID !PID_CLEAN!)...
  taskkill /PID !PID_CLEAN! /T /F >nul 2>&1
)

echo Fertig.
pause