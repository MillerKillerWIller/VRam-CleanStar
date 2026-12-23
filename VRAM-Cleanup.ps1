[CmdletBinding()]
param(
    [ValidateRange(1, 65536)]
    [int]$MinMB = 150
)

# VRAM-Cleanup.ps1
# Zeigt GPU-Speicherverbrauch der aktuellen Windows-Sitzung und merkt
# ALLE Prozesse zum Beenden vor, die weder in $ProtectedApps noch in $AllowedApps stehen.
# (Browser wie AviraSecureBrowser / Chrome / Edge etc. und OpenCode werden mit erfasst.)

$ErrorActionPreference = 'Stop'

# -----------------------------------------------------------------------------
# KONFIGURATION
# Alles, was in $AllowedApps ODER $ProtectedApps steht, wird NICHT beendet.
# Alles andere ab $MinMB landet in der Liste zum Beenden.
# ProcessName ohne .exe eintragen; genaue Namen stehen in der Ausgabetabelle.
# -----------------------------------------------------------------------------
$AllowedApps = @(
    # Hier nur Programme eintragen, die du explizit BEHALTEN willst (Ausnahmen).
    # Browser (AviraSecureBrowser, chrome, msedge, firefox, brave, opera, opera_gx, vivaldi)
    # und OpenCode stehen hier bewusst NICHT drin, damit sie geschlossen werden.
)

# System-, Treiber- und Sicherheitsprozesse, die niemals beendet werden dürfen.
$ProtectedApps = @(
    # Windows-Kern und Anmeldung
    'System', 'Idle', 'Registry', 'smss', 'csrss', 'wininit', 'services',
    'lsass', 'svchost', 'winlogon', 'fontdrvhost', 'dwm', 'sihost',
    'taskhostw', 'taskhostex', 'explorer', 'StartMenuExperienceHost',
    'ShellExperienceHost', 'SearchHost', 'SearchIndexer', 'RuntimeBroker',
    'ApplicationFrameHost', 'WmiPrvSE', 'spoolsv', 'audiodg', 'ctfmon',
    'conhost', 'dllhost', 'dasHost', 'Taskmgr', 'cmd', 'powershell',
    'pwsh', 'WindowsTerminal', 'OpenConsole',

    # Windows-Sicherheit / Defender
    'SecurityHealthService', 'SecurityHealthSystray', 'MsMpEng', 'NisSrv',
    'Sense', 'MsSense', 'MpDefenderCoreService',

    # AMD-Grafik / Treiber
    'RadeonSoftware', 'AMDRSServ', 'AMDRSSrcExt', 'atiesrxx', 'atieclxx',
    'AMDNoiseSuppression', 'AMDExternalEventsClient',

    # Audio- und Gerätekomponenten
    'RtkAudioService64', 'RtkAudUService64', 'NahimicService'
)

$AllowedSet = @{}
foreach ($name in $AllowedApps) { $AllowedSet[$name] = $true }
$ProtectedSet = @{}
foreach ($name in $ProtectedApps) { $ProtectedSet[$name] = $true }

function Get-SameProcess {
    param([Parameter(Mandatory = $true)]$Entry)

    try {
        $current = Get-Process -Id $Entry.PID -ErrorAction Stop
        # Schutz gegen versehentlich wiederverwendete PIDs.
        if ($Entry.StartTime -and $current.StartTime -ne $Entry.StartTime) {
            return $null
        }
        return $current
    }
    catch {
        return $null
    }
}

Write-Host ''
Write-Host '==============================================' -ForegroundColor Cyan
Write-Host '          GPU / VRAM - Prozessanalyse' -ForegroundColor Cyan
Write-Host '==============================================' -ForegroundColor Cyan
Write-Host ("Schwellwert: {0} MB | Sitzung: aktueller Benutzer" -f $MinMB)
Write-Host 'Modus: Alle Prozesse, die nicht in AllowedApps/ProtectedApps stehen, werden vorgemerkt.' -ForegroundColor Yellow
Write-Host ''

try {
    $currentSession = (Get-Process -Id $PID -ErrorAction Stop).SessionId
    $counterSamples = (Get-Counter -Counter '\GPU Process Memory(*)\Local Usage' -ErrorAction Stop).CounterSamples
}
catch {
    Write-Host 'GPU-Leistungsindikator konnte nicht gelesen werden.' -ForegroundColor Red
    Write-Host 'Prüfe, ob Windows den Indikator unterstützt und der Grafiktreiber korrekt installiert ist.'
    Write-Host ("Details: {0}" -f $_.Exception.Message) -ForegroundColor DarkGray
    exit 2
}

$processCache = @{}
$rawRows = foreach ($sample in $counterSamples) {
    if ($sample.InstanceName -match 'pid_(\d+)') {
        $processId = [int]$matches[1]
        if ($processId -le 0) { continue }

        if (-not $processCache.ContainsKey($processId)) {
            try {
                $processCache[$processId] = Get-Process -Id $processId -ErrorAction Stop
            }
            catch {
                $processCache[$processId] = $null
            }
        }

        $process = $processCache[$processId]
        if ($null -eq $process) { continue }
        if ($process.SessionId -ne $currentSession) { continue }

        [pscustomobject]@{
            PID   = $processId
            Bytes = [double]$sample.CookedValue
        }
    }
}

$gpuRows = @(
    $rawRows |
        Group-Object -Property PID |
        ForEach-Object {
            $processId = [int]$_.Name
            $process = $processCache[$processId]
            if ($null -eq $process) { return }

            $sumBytes = ($_.Group | Measure-Object -Property Bytes -Sum).Sum
            if ($null -eq $sumBytes -or $sumBytes -lt 0) { return }

            $windowTitle = ''
            $startTime = $null
            try { $windowTitle = $process.MainWindowTitle } catch { }
            try { $startTime = $process.StartTime } catch { }

            $processName = $process.ProcessName
            if ($ProtectedSet.ContainsKey($processName) -or $processId -eq $PID) {
                $status = 'GESCHÜTZT'
            }
            elseif ($AllowedSet.ContainsKey($processName)) {
                $status = 'ERLAUBT (BEHALTEN)'
            }
            else {
                $status = 'ZUM BEENDEN'
            }

            [pscustomobject]@{
                Name       = $processName
                PID        = $processId
                MB         = [math]::Round(($sumBytes / 1MB), 1)
                Status     = $status
                Fenster    = $windowTitle
                StartTime  = $startTime
            }
        } |
        Sort-Object -Property MB -Descending
)

if ($gpuRows.Count -eq 0) {
    Write-Host 'Keine GPU-Prozessdaten für die aktuelle Benutzersitzung gefunden.' -ForegroundColor Yellow
    exit 0
}

# Ab 50 MB anzeigen, damit auch kleinere Verbraucher sichtbar sind.
$displayRows = @($gpuRows | Where-Object { $_.MB -ge 50 })
if ($displayRows.Count -eq 0) {
    Write-Host 'Kein Prozess belegt mindestens 50 MB lokalen GPU-Speicher.' -ForegroundColor Green
    exit 0
}

Write-Host 'GPU-Speicherverbrauch (ab 50 MB):' -ForegroundColor Cyan
$displayRows |
    Select-Object Name, PID, MB, Status, Fenster |
    Format-Table -AutoSize -Wrap

# Alle Prozesse >= $MinMB, die WEDER in ProtectedApps NOCH in AllowedApps stehen.
$candidates = @(
    $gpuRows |
        Where-Object {
            $_.MB -ge $MinMB -and
            $_.PID -ne $PID -and
            -not $AllowedSet.ContainsKey($_.Name) -and
            -not $ProtectedSet.ContainsKey($_.Name)
        } |
        Sort-Object -Property MB -Descending
)

if ($candidates.Count -eq 0) {
    Write-Host ''
    Write-Host ("Keine zu beendenden Programme erreichen {0} MB." -f $MinMB) -ForegroundColor Green
    exit 0
}

Write-Host ''
Write-Host 'Diese Programme stehen weder in AllowedApps noch in ProtectedApps und können geschlossen werden:' -ForegroundColor Yellow
$candidates | Select-Object Name, PID, MB, Fenster | Format-Table -AutoSize -Wrap
Write-Host 'Achtung: Browser-Tabs, offene Projekte (z. B. OpenCode) oder ungespeicherte Arbeit können betroffen sein.' -ForegroundColor Yellow

$confirm = Read-Host 'Programme geordnet schließen? (J/N)'
if ($confirm -notmatch '^(j|ja)$') {
    Write-Host 'Abgebrochen. Es wurde nichts beendet.' -ForegroundColor Gray
    exit 0
}

# Erst normale Fenster-Schließanforderung senden – kein taskkill /T.
foreach ($group in ($candidates | Group-Object -Property Name)) {
    Write-Host ("Schließe {0} ..." -f $group.Name) -ForegroundColor Cyan
    foreach ($entry in $group.Group) {
        $process = Get-SameProcess -Entry $entry
        if ($null -eq $process) { continue }

        try {
            if ($process.MainWindowHandle -ne 0) {
                [void]$process.CloseMainWindow()
            }
        }
        catch {
            Write-Host ("  PID {0}: Schließanforderung nicht möglich." -f $entry.PID) -ForegroundColor DarkYellow
        }
    }
}

# Bis zu 8 Sekunden auf das reguläre Beenden warten.
for ($i = 0; $i -lt 8; $i++) {
    $remaining = @(
        foreach ($entry in $candidates) {
            if ($null -ne (Get-SameProcess -Entry $entry)) { $entry }
        }
    )
    if ($remaining.Count -eq 0) { break }
    Start-Sleep -Seconds 1
}

if ($remaining.Count -eq 0) {
    Write-Host 'Alle ausgewählten Programme wurden regulär geschlossen.' -ForegroundColor Green
    exit 0
}

Write-Host ''
Write-Host 'Noch laufende Prozesse:' -ForegroundColor Yellow
$remaining | Select-Object Name, PID, MB | Format-Table -AutoSize
Write-Host 'Erzwungenes Beenden kann ungespeicherte Daten verlieren.' -ForegroundColor Red

$forceConfirm = Read-Host 'Diese verbleibenden Prozesse trotzdem erzwingen? (J/N)'
if ($forceConfirm -notmatch '^(j|ja)$') {
    Write-Host 'Die verbliebenen Prozesse wurden nicht erzwungen beendet.' -ForegroundColor Gray
    exit 0
}

foreach ($entry in $remaining) {
    # Vor dem Stoppen nochmals Name, Sitzung, Schutz-/Ausnahmeliste und PID-Startzeit prüfen.
    $process = Get-SameProcess -Entry $entry
    if ($null -eq $process) { continue }
    if ($process.Id -eq $PID) { continue }
    if ($process.SessionId -ne $currentSession) { continue }
    if ($AllowedSet.ContainsKey($process.ProcessName)) { continue }
    if ($ProtectedSet.ContainsKey($process.ProcessName)) { continue }

    try {
        Stop-Process -Id $process.Id -Force -ErrorAction Stop
        Write-Host ("Beendet: {0} (PID {1})" -f $process.ProcessName, $process.Id) -ForegroundColor Green
    }
    catch {
        Write-Host ("Konnte PID {0} nicht beenden: {1}" -f $process.Id, $_.Exception.Message) -ForegroundColor Red
    }
}

Write-Host ''
Write-Host 'Fertig.' -ForegroundColor Cyan
