<#
.SYNOPSIS
    VRAM-CleanStar Lite+
    ALLES darf weg AUSSER Windows-Kern, Treiber, Sicherheit, eigene Prozesse, Spiele.
#>

#Requires -Version 5.1
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

# ─── PARAMETERS ──────────────────────────────────────────────────────
$MinMB = 50
$Force = $false
$DryRun = $false
$ListOnly = $false

# Parse arguments manually
if ($args) {
    for ($i = 0; $i -lt $args.Count; $i++) {
        switch -Wildcard ($args[$i]) {
            '-MinMB' { if ($i+1 -lt $args.Count) { $MinMB = [int]$args[$i+1]; $i++ } }
            '-Force' { $Force = $true }
            '-DryRun' { $DryRun = $true }
            '-ListOnly' { $ListOnly = $true }
        }
    }
}

# ─── BUILT-IN PROTECTED NAMES (immer geschuetzt) ──────────────────────
$ProtectedNames = @(
    # Windows-Kern / Sitzung / Shell
    'system','idle','registry','memory compression','secure system','smss','csrss','wininit',
    'services','lsass','lsaiso','winlogon','fontdrvhost','dwm','sihost','taskhostw','taskhostex',
    'explorer','startmenuexperiencehost','shellexperiencehost','searchhost','searchapp',
    'searchindexer','searchprotocolhost','searchfilterhost','runtimebroker','applicationframehost',
    'wmiprvse','spoolsv','audiodg','ctfmon','conhost','dllhost','dashost','taskmgr','cmd',
    'powershell','powershell_ise','pwsh','windowsterminal','openconsole','userinit','logonui',
    'consent','widgets','widgetservice','textinputhost','systemsettings','lockapp',
    'backgroundtaskhost','comppkgsrv','smartscreen','shellhost','svchost','taskhost',
    # Sicherheit / Defender / Wartung
    'securityhealthhost','securityhealthservice','securityhealthsystray','securityhealthui',
    'sechealthui','msmpeng','nissrv','sense','mssense','mpdefendercoreservice','mpcmdrun',
    'mpcopyaccelerator','sgrmbroker','wsc_proxy','trustedinstaller','tiworker','mousocoreworker',
    'usoclient','waasmedicsvc','waasmedicagent','wuauclt','sppextcomobj','sppsvc','compattelrunner',
    'devicecensus','wmiaprv','winmgmt','msiexec','unsecapp','wudfhost','wudfcompanionhost',
    # Windows Game Bar
    'gamebar','gamebarftserver','xboxgamebarwidgets','gamebarpresencewriter',
    # Audio-/Eingabe-/Geraetetreiber
    'rtkaudioservice64','rtkauduservice64','rtkaudiouniversalservice','nahimicservice',
    'nahimicsvc32','nahimicsvc64','nahimic','amdnoisesuppression','amdexternaleventsclient',
    'syntpenh','syntpenhservice','syntphelper','etdctrl','etdservice','apntex','apoint','setpoint'
) | ForEach-Object { $_.ToLowerInvariant() }
$ProtectedSet = @{}
foreach ($n in $ProtectedNames) { $ProtectedSet[$n] = $true }

# ─── PROTECTED PATTERNS (Treiber/Hersteller, regex, case-insensitive) ───
$ProtectedPatterns = @(
    '^(amd|atie|radeon)',
    '^nv(container|display|sphelper|telemetry|backend|profileupdater|overlay|share|web helper|app|camera|topps|node|ngx|ofr|fvs|drs)',
    '^nvidia (share|overlay|app|web helper|geforce overlay|container|telemetry|backend|display)',
    '^(igfx|intel.*graphics|intel.*audio|intelcphdcpsvc|inteldisplay|intel\(r\) ?graphics)',
    '^(rtk|realtek|nahimic)',
    '^(syntp|etd|elan|setpoint|apntex|apoint)',
    '^(wudf|wdf)'
)

# ─── KNOWN GAME NAMES (nie beenden) ──────────────────────────────────
$GameNames = @(
    'cs2','valorant','valorant-win64-shipping','cyberpunk2077','gta5','gta5_enhanced','gtav',
    'rdr2','eldenring','league of legends','dota2','fortniteclient-win64-shipping',
    'fortniteclient-win64-shipping-eac','escapefromtarkov','starfield','baldursgate3','bg3',
    'bg3_dx11','helldivers2','aion2','civ3conquests','civ3conquests-unmodded','overwatch',
    'destiny2','warframe','r5apex','witcher3','hogwartslegacy','re4','residentevil4',
    'monsterhunterworld','monsterhunterrise','mhwilds','fivem','rustclient','dayz','ark',
    'arksa','arkshooterclient','rainbowsix','rainbowsix_dx11','r6','siege','thefinals',
    'thefinals_win64_shipping','marvelrivals','marvelrivals-win64-shipping',
    'deltaforceclient-win64-shipping','oncehuman','oncehuman-win64-shipping','spacemarine2',
    'blackmythwukong','blackmythwukong-win64-shipping','poe2','pathofexile','pathofexile2',
    'pathofexilesteam','diablo iv','diabloiv','worldofwarcraft','wow','wowclassic','d2r',
    'hearthstone','leagueclient','leagueclientux','leagueclientuxrender'
) | ForEach-Object { $_.ToLowerInvariant() }
$GameSet = @{}
foreach ($g in $GameNames) { $GameSet[$g] = $true }

# ─── GAME PATH RULES ─────────────────────────────────────────────────
$GamePathRules = @(
    @{ Pattern = '\\steamapps\\common\\'; RequireMB = 0 },
    @{ Pattern = '\\epic games\\'; RequireMB = 0 },
    @{ Pattern = '\\gog games\\'; RequireMB = 0 },
    @{ Pattern = '\\gog galaxy\\games\\'; RequireMB = 0 },
    @{ Pattern = '\\ubisoft game launcher\\games\\'; RequireMB = 0 },
    @{ Pattern = '\\ea games\\'; RequireMB = 0 },
    @{ Pattern = '\\xboxgames\\'; RequireMB = 0 },
    @{ Pattern = '\\riot games\\'; RequireMB = 0 },
    @{ Pattern = '\\battle.net\\'; RequireMB = 0 },
    @{ Pattern = '\\amazon games\\'; RequireMB = 0 },
    @{ Pattern = '\\rockstar games\\'; RequireMB = 0 },
    @{ Pattern = '\\bethesda.net launcher\\games\\'; RequireMB = 0 },
    @{ Pattern = '\\itch\\apps\\'; RequireMB = 0 },
    @{ Pattern = '\\itch\\games\\'; RequireMB = 0 },
    @{ Pattern = '\\games\\'; RequireMB = 100 }
)

# ─── HELPERS ─────────────────────────────────────────────────────────
function Get-ProcessNameKey($name) {
    if ([string]::IsNullOrWhiteSpace($name)) { return $null }
    $n = $name.Trim().Trim('"').Trim()
    if ($n -match '[\\/]') { try { $n = [IO.Path]::GetFileName($n) } catch { return $null } }
    if ($n -match '\.exe$') { $n = $n.Substring(0, $n.Length - 4) }
    $n = $n.Trim().ToLowerInvariant()
    if ($n.Length -lt 1 -or $n.Length -gt 200) { return $null }
    if ($n -match '[\\/:*?"<>|\r\n\t]') { return $null }
    if ($n -match '^\.+$') { return $null }
    return $n
}

function Is-Protected($nameKey, $path) {
    if ($ProtectedSet.ContainsKey($nameKey)) { return $true }
    foreach ($pat in $ProtectedPatterns) {
        if ($nameKey -match $pat) { return $true }
    }
    # Windows-Pfad pruefen
    if (-not [string]::IsNullOrWhiteSpace($path)) {
        try { $full = [IO.Path]::GetFullPath($path) } catch { $full = $path }
        $winDir = $env:SystemRoot
        if (-not [string]::IsNullOrWhiteSpace($winDir)) {
            $prefix = $winDir.TrimEnd('\') + '\'
            if ($full.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) { return $true }
        }
        if ($full -match '\\WindowsApps\\' -or $full -match '\\SystemApps\\') { return $true }
    }
    return $false
}

function Is-Game($nameKey, $path) {
    if ($GameSet.ContainsKey($nameKey)) { return $true }
    if (-not [string]::IsNullOrWhiteSpace($path)) {
        try { $full = [IO.Path]::GetFullPath($path) } catch { $full = $path }
        foreach ($rule in $GamePathRules) {
            if ($full -match $rule.Pattern) {
                if ($rule.RequireMB -eq 0) { return $true }
            }
        }
    }
    return $false
}

function Get-OwnProcessIds {
    $ids = @{}
    $cur = $PID
    while ($cur -gt 0) {
        if ($ids.ContainsKey($cur)) { break }
        $ids[$cur] = $true
        try {
            $proc = Get-CimInstance Win32_Process -Filter "ProcessId=$cur" -ErrorAction Stop
            if ($null -eq $proc) { break }
            $parent = [int]$proc.ParentProcessId
            if ($parent -le 0 -or $ids.ContainsKey($parent)) { break }
            $ids[$parent] = $true
            $cur = $parent
        } catch { break }
    }
    return $ids
}

# ─── GPU / VRAM via Get-Counter (kein Add-Type, keine WMI-Klassen) ────
function Get-GpuAdapterInfo {
    $adapters = @()
    try {
        $counters = Get-Counter -ListSet 'GPU Process Memory' -ErrorAction SilentlyContinue
        if ($null -ne $counters) {
            $paths = $counters.Paths | Where-Object { $_ -match '\\Dedicated Usage$' }
            foreach ($p in $paths) {
                # Match: \\machine\gpu process memory(pid_X_luid_Y_phys_Z)\dedicated usage
                if ($p -match 'gpu process memory\(pid_(\d+)_luid_([^\)]+)\)') {
                    $adapterName = $matches[2]
                    if (-not ($adapters | Where-Object { $_.Name -eq $adapterName })) {
                        $adapters += @{ Name = $adapterName; Index = $adapters.Count }
                    }
                }
            }
        }
    } catch { }
    if ($adapters.Count -eq 0) {
        # Fallback: CIM Win32_VideoController
        try {
            $gpus = Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue
            if ($gpus) {
                $i = 0
                foreach ($g in $gpus) {
                    if (-not [string]::IsNullOrWhiteSpace($g.Name)) {
                        $adapters += @{ Name = $g.Name; Index = $i }
                        $i++
                    }
                }
            }
        } catch { }
    }
    if ($adapters.Count -eq 0) {
        $adapters += @{ Name = 'GPU 0'; Index = 0 }
    }
    return $adapters
}

function Get-GpuProcessMemory {
    # Returns hashtable: PID -> total dedicated bytes across all adapters
    $result = @{}
    try {
        $counters = Get-Counter -ListSet 'GPU Process Memory' -ErrorAction SilentlyContinue
        if ($null -ne $counters) {
            $paths = $counters.Paths | Where-Object { $_ -match '\\Dedicated Usage$' }
            if ($paths.Count -gt 0) {
                $samples = Get-Counter -Counter $paths -MaxSamples 1 -ErrorAction SilentlyContinue
                if ($null -ne $samples -and $samples.CounterSamples.Count -gt 0) {
                    foreach ($sample in $samples.CounterSamples) {
                        # Match: \\machine\gpu process memory(pid_1164_luid_0x00000000_0x000128c5_phys_0)\dedicated usage
                        if ($sample.Path -match 'gpu process memory\(pid_(\d+)_luid_([^\)]+)\)') {
                            $procId = [int]$matches[1]
                            $adapter = $matches[2]
                            if ($procId -gt 0) {
                                $bytes = [long]$sample.CookedValue
                                if (-not $result.ContainsKey($procId)) { $result[$procId] = 0 }
                                $result[$procId] += $bytes
                            }
                        }
                    }
                }
            }
        }
    } catch { }
    return $result
}

# ─── MAIN ────────────────────────────────────────────────────────────
Write-Host "=== VRAM-CleanStar Lite+ ===" -ForegroundColor Cyan
Write-Host ""

# GPU Info
$adapters = Get-GpuAdapterInfo
Write-Host "GPU-Adapter: $($adapters.Count) erkannt" -ForegroundColor Gray
foreach ($a in $adapters) { Write-Host "  [$($a.Index)] $($a.Name)" -ForegroundColor Gray }

# VRAM-Snapshot
Write-Host "`nErmittle GPU-Prozess-Speicher..." -NoNewline
$gpuMem = Get-GpuProcessMemory
Write-Host " fertig. $($gpuMem.Count) Prozesse mit VRAM-Nutzung." -ForegroundColor Green

# Eigene Prozesse
$ownIds = Get-OwnProcessIds
$ownPids = @($ownIds.Keys)
Write-Host "Eigene Prozesskette (geschuetzt): $($ownPids.Count) PIDs" -ForegroundColor Gray

# Alle Prozesse holen
$allProcs = @{}
foreach ($p in Get-Process -ErrorAction SilentlyContinue) { $allProcs[$p.Id] = $p }

# Kandidaten sammeln + geschuetzte Prozesse tracken
$candidates = @()
$protectedProcs = @()
foreach ($procId in $gpuMem.Keys) {
    $bytes = $gpuMem[$procId]
    $mb = [math]::Round($bytes / 1MB, 1)
    if ($mb -lt $MinMB) { continue }

    if (-not $allProcs.ContainsKey($procId)) { continue }
    $proc = $allProcs[$procId]
    $nameKey = Get-ProcessNameKey $proc.ProcessName
    if ($null -eq $nameKey) { continue }

    # Schutzpruefungen
    $protectReason = $null
    if ($ownIds.ContainsKey($procId)) { $protectReason = 'Eigener Prozess' }
    elseif (Is-Game $nameKey $proc.Path) { $protectReason = 'Spiel' }
    elseif (Is-Protected $nameKey $proc.Path) { $protectReason = 'Windows/Treiber/Sicherheit' }

    if ($protectReason) {
        $protectedProcs += @{
            Pid        = $procId
            NameKey    = $nameKey
            VRAM_MB    = $mb
            Reason     = $protectReason
            MainWindow = $proc.MainWindowTitle
        }
        continue
    }

    $candidates += @{
        Pid        = $procId
        Name       = $proc.ProcessName
        NameKey    = $nameKey
        Path       = $proc.Path
        VRAM_MB    = $mb
        MainWindow = $proc.MainWindowTitle
    }
}

if ($candidates.Count -eq 0) {
    Write-Host "`nKeine schliessbaren Prozesse mit >= ${MinMB}MB VRAM gefunden." -ForegroundColor Yellow
    if (-not $ListOnly) { Read-Host "`nDruecke Enter zum Beenden" }
    exit 0
}

# Sortieren: VRAM absteigend
$candidates = $candidates | Sort-Object { -$_.VRAM_MB }

Write-Host "`n=== SCHLIESSBARE PROZESSE (VRAM >= ${MinMB}MB) ===" -ForegroundColor Cyan
$totalMB = 0
foreach ($c in $candidates) {
    $totalMB += $c.VRAM_MB
    $win = if ($c.MainWindow) { " | $($c.MainWindow)" } else { "" }
    Write-Host "  PID $($c.Pid)  $($c.NameKey)  $($c.VRAM_MB) MB$win"
}
Write-Host "`nGesamt VRAM freigebar: $([math]::Round($totalMB,1)) MB" -ForegroundColor Green

# Geschuetzte Prozesse anzeigen (separater Reiter)
if ($protectedProcs.Count -gt 0) {
    $protTotal = 0
    foreach ($p in $protectedProcs) { $protTotal += $p.VRAM_MB }
    Write-Host "`n=== GESCHUETZTE PROZESSE (VRAM >= ${MinMB}MB) ===" -ForegroundColor DarkGray
    Write-Host "Diese werden NICHT beendet (System/Treiber/Spiele/Eigene Prozesse):" -ForegroundColor DarkGray
    foreach ($p in ($protectedProcs | Sort-Object { -$_.VRAM_MB })) {
        $win = if ($p.MainWindow) { " | $($p.MainWindow)" } else { "" }
        Write-Host "  PID $($p.Pid)  $($p.NameKey)  $($p.VRAM_MB) MB  [$($p.Reason)]$win" -ForegroundColor DarkGray
    }
    Write-Host "`nGeschuetzte VRAM gesamt: $([math]::Round($protTotal,1)) MB" -ForegroundColor DarkGray
}

if ($ListOnly -or $DryRun) {
    if (-not $Force) { Read-Host "`nDruecke Enter zum Beenden" }
    exit 0
}

# Bestaetigung
if (-not $Force) {
    $confirm = Read-Host "`nDiese $($candidates.Count) Prozesse beenden? (j/N)"
    if ($confirm -notin @('j','J','y','Y','ja','Ja','yes','Yes')) {
        Write-Host "Abgebrochen." -ForegroundColor Yellow
        Read-Host "Druecke Enter zum Beenden"
        exit 0
    }
}

# Beenden
Write-Host "`nBeende Prozesse..." -ForegroundColor Cyan
$closed = 0
$failed = 0
$freedMB = 0
foreach ($c in $candidates) {
    try {
        $proc = Get-Process -Id $c.Pid -ErrorAction Stop
        $vramBefore = $c.VRAM_MB
        $proc.CloseMainWindow()
        Start-Sleep -Milliseconds 500
        if (-not $proc.HasExited) {
            $proc.Kill()
            $proc.WaitForExit(3000)
        }
        if ($proc.HasExited) {
            Write-Host "  OK $($c.NameKey) (PID $($c.Pid)) - war $vramBefore MB" -ForegroundColor Green
            $closed++
            $freedMB += $vramBefore
        } else {
            Write-Host "  FEHLER $($c.NameKey) (PID $($c.Pid)) - Timeout" -ForegroundColor Red
            $failed++
        }
    } catch {
        Write-Host "  FEHLER $($c.NameKey) (PID $($c.Pid)) - $($_.Exception.Message)" -ForegroundColor Red
        $failed++
    }
}

Write-Host "`n=== ERGEBNIS ===" -ForegroundColor Cyan
Write-Host "Geschlossen: $closed"
Write-Host "Fehlgeschlagen: $failed"
Write-Host "VRAM freigegeben: $([math]::Round($freedMB,1)) MB"

Read-Host "`nDruecke Enter zum Beenden"