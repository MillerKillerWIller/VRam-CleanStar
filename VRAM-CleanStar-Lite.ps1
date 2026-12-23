#Requires -Version 5.1
<#
    VRAM-CleanStar Lite - One-Click GPU/VRAM Optimizer (Optimized)
    Standalone: keine Modul-Abhängigkeiten, direkter Get-Counter-Zugriff,
    eingebaute Schutzlisten, minimaler Overhead. Start in ~1-2s.
#>

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

$script:ScriptRoot = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }

# -----------------------------------------------------------------------------
# Embedded Protection Lists (aus Catalog extrahiert, nur das Nötigste)
# -----------------------------------------------------------------------------
$script:ProtectedNames = @(
    # Windows-Kern / Shell / Session
    'System','Idle','Registry','smss','csrss','wininit','services','lsass','svchost',
    'winlogon','fontdrvhost','dwm','sihost','taskhostw','taskhostex','explorer',
    'StartMenuExperienceHost','ShellExperienceHost','SearchHost','SearchIndexer',
    'RuntimeBroker','ApplicationFrameHost','WmiPrvSE','spoolsv','audiodg','ctfmon',
    'conhost','dllhost','dasHost','Taskmgr','cmd','powershell','pwsh','WindowsTerminal',
    'OpenConsole','userinit','LogonUI','consent','Widgets','WidgetService',
    'TextInputHost','SystemSettings','LockApp','backgroundTaskHost','CompPkgSrv',
    'smartscreen','ShellHost','SecurityHealthHost','SecurityHealthService',
    'SecurityHealthSystray','SecurityHealthUI','SecHealthUI','MsMpEng','NisSrv',
    'Sense','MsSense','MpDefenderCoreService','MpCmdRun','MpCopyAccelerator',
    'SgrmBroker','wsc_proxy','TrustedInstaller','TiWorker','MoUsoCoreWorker',
    'UsoClient','WaaSMedicSvc','WaasMedicAgent','wuauclt','SppExtComObj','sppsvc',
    'CompatTelRunner','DeviceCensus','WmiApSrv','winmgmt','msiexec','unsecapp',
    'WUDFHost','WUDFCompanionHost','GameBar','GameBarFTServer','XboxGameBarWidgets',
    'GameBarPresenceWriter','msedgewebview2',
    # Audio/Input Treiber
    'RtkAudioService64','RtkAudUService64','RtkAudioUniversalService','NahimicService',
    'NahimicSvc32','NahimicSvc64','Nahimic','AMDNoiseSuppression','AMDExternalEventsClient',
    'SynTPEnh','SynTPEnhService','SynTPHelper','ETDCtrl','ETDService','ApntEx','Apoint','SetPoint'
)
$script:ProtectedSet = @{}
foreach ($n in $script:ProtectedNames) { $script:ProtectedSet[$n.ToLowerInvariant()] = $true }

# Schutz-Muster (Regex) für Treiber/Hersteller-Prozesse
$script:ProtectedPatterns = @(
    '^(amd|atie|radeon)',
    '^nv(container|display|sphelper|telemetry|backend|profileupdater|overlay|share|web helper|app|camera|topps|node|ngx|ofr|fvs|drs)',
    '^nvidia (share|overlay|app|web helper|geforce overlay|container|telemetry|backend|display)',
    '^(igfx|intel.*graphics|intel.*audio|intelcphdcpsvc|inteldisplay|intel\(r\) ?graphics)',
    '^(rtk|realtek|nahimic)',
    '^(syntp|etd|elan|setpoint|apntex|apoint)',
    '^(wudf|wdf)'
)

# Bekannte Spiele (nie beenden)
$script:GameNames = @(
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
)
$script:GameSet = @{}
foreach ($g in $script:GameNames) { $script:GameSet[$g.ToLowerInvariant()] = $true }

# Erlaubte Kandidaten-Kategorien (Gaming-Profil Äquivalent)
$script:AllowedCategories = @{
    'chrome'='Browser'; 'msedge'='Browser'; 'firefox'='Browser'; 'brave'='Browser';
    'opera'='Browser'; 'opera_gx'='Browser'; 'vivaldi'='Browser'; 'chromium'='Browser';
    'yandex'='Browser'; 'waterfox'='Browser'; 'librewolf'='Browser'; 'floorp'='Browser';
    'arc'='Browser'; 'zen'='Browser';
    'discord'='Messenger'; 'discordptb'='Messenger'; 'discordcanary'='Messenger';
    'slack'='Messenger'; 'teams'='Messenger'; 'ms-teams'='Messenger'; 'whatsapp'='Messenger';
    'whatsappdesktop'='Messenger'; 'telegram'='Messenger'; 'signal'='Messenger';
    'skype'='Messenger'; 'zoom'='Messenger'; 'webex'='Messenger'; 'viber'='Messenger';
    'line'='Messenger'; 'element'='Messenger'; 'mattermost'='Messenger'; 'guilded'='Messenger';
    'ts3client_win64'='Messenger'; 'ts3client_win32'='Messenger'; 'mumble'='Messenger';
    'steam'='Launcher'; 'epicgameslauncher'='Launcher'; 'battle.net'='Launcher';
    'ubisoftconnect'='Launcher'; 'upc'='Launcher'; 'eadesktop'='Launcher'; 'origin'='Launcher';
    'goggalaxy'='Launcher'; 'galaxyclient'='Launcher'; 'riotclientservices'='Launcher';
    'riot client'='Launcher'; 'xboxpcapp'='Launcher'; 'gamingapp'='Launcher';
    'bethesdanetlauncher'='Launcher'; 'rockstargameslauncher'='Launcher'; 'itch'='Launcher';
    'playnite'='Launcher'; 'heroic'='Launcher'; 'amazongames'='Launcher';
    'spotify'='Media'; 'itunes'='Media'; 'applemusic'='Media'; 'vlc'='Media'; 'mpv'='Media';
    'mpvnet'='Media'; 'potplayermini64'='Media'; 'potplayermini'='Media'; 'foobar2000'='Media';
    'aimp'='Media'; 'winamp'='Media'; 'musicbee'='Media'; 'tidal'='Media'; 'deezer'='Media';
    'amazon music'='Media'; 'plex'='Media'; 'plexamp'='Media'; 'plexmediaplayer'='Media';
    'kodi'='Media'; 'stremio'='Media'; 'mpc-hc64'='Media'; 'mpc-be64'='Media';
    'obs64'='OverlayCapture'; 'obs32'='OverlayCapture'; 'obs'='OverlayCapture';
    'streamlabs obs'='OverlayCapture'; 'streamlabs'='OverlayCapture'; 'medal'='OverlayCapture';
    'medalencoder'='OverlayCapture'; 'overwolf'='OverlayCapture'; 'outplayed'='OverlayCapture';
    'sharex'='OverlayCapture'; 'screentogif'='OverlayCapture'; 'bandicam'='OverlayCapture';
    'fraps'='OverlayCapture'; 'xsplit.core'='OverlayCapture'; 'xsplitbroadcaster'='OverlayCapture';
    'rivaturerstatisticsserver'='OverlayCapture'; 'nvidia broadcast'='OverlayCapture';
    'icue'='RgbMonitoring'; 'lghub'='RgbMonitoring'; 'lghub_agent'='RgbMonitoring';
    'armourycrate'='RgbMonitoring'; 'armourycrate.usersessionhelper'='RgbMonitoring';
    'aura'='RgbMonitoring'; 'rzsynapse'='RgbMonitoring'; 'razer synapse'='RgbMonitoring';
    'nzxt cam'='RgbMonitoring'; 'hwinfo64'='RgbMonitoring'; 'hwinfo32'='RgbMonitoring';
    'msiafterburner'='RgbMonitoring'; 'gpu-z'='RgbMonitoring'; 'openhardwaremonitor'='RgbMonitoring';
    'librehardwaremonitor'='RgbMonitoring'; 'coretemp'='RgbMonitoring'; 'hwmonitor'='RgbMonitoring';
    'signalrgb'='RgbMonitoring'; 'openrgb'='RgbMonitoring'; 'firestorm'='RgbMonitoring'; 'trixx'='RgbMonitoring';
    'wallpaper64'='Widget'; 'wallpaper32'='Widget'; 'rainmeter'='Widget';
    'lively'='Widget'; 'livelywallpaper'='Widget'; 'translucenttb'='Widget';
}

# -----------------------------------------------------------------------------
# Hilfsfunktionen
# -----------------------------------------------------------------------------
function Write-LiteSection { param([string]$Text) Write-Host ''; Write-Host ("=== $Text ===") -ForegroundColor Cyan }
function Write-LiteInfo  { param([string]$Text) Write-Host $Text }
function Write-LiteOk    { param([string]$Text) Write-Host $Text -ForegroundColor Green }
function Write-LiteWarn  { param([string]$Text) Write-Host $Text -ForegroundColor Yellow }
function Write-LiteErr   { param([string]$Text) Write-Host $Text -ForegroundColor Red }

function Format-LiteMB {
    param($Bytes, [int]$Decimals = 1)
    if ($null -eq $Bytes) { return 'n/a' }
    $v = [math]::Round([double]$Bytes / 1MB, $Decimals)
    return $v.ToString("N$Decimals", [Globalization.CultureInfo]::CurrentCulture)
}

function Read-LiteConfirm {
    param([string]$Prompt, [switch]$DefaultYes)
    $suffix = if ($DefaultYes) { ' [J/n]: ' } else { ' [j/N]: ' }
    $line = Read-Host ($Prompt + $suffix)
    if ($null -eq $line) { return $false }
    $t = $line.Trim().ToLowerInvariant()
    if ($t -in @('j','ja','y','yes')) { return $true }
    if ($t -in @('n','nein','no')) { return $false }
    return [bool]$DefaultYes
}

function Test-LiteProtected {
    param([string]$Name)
    $n = $Name.ToLowerInvariant()
    if ($script:ProtectedSet.ContainsKey($n)) { return $true }
    foreach ($pat in $script:ProtectedPatterns) {
        if ($n -match $pat) { return $true }
    }
    return $false
}

function Test-LiteGame {
    param([string]$Name)
    $n = $Name.ToLowerInvariant()
    return $script:GameSet.ContainsKey($n)
}

function Get-LiteCategory {
    param([string]$Name)
    $n = $Name.ToLowerInvariant()
    if ($script:AllowedCategories.ContainsKey($n)) { return $script:AllowedCategories[$n] }
    return $null
}

# -----------------------------------------------------------------------------
# GPU-Messung via Get-Counter + CIM (schnell, keine Add-Type Kompilierung)
# -----------------------------------------------------------------------------
function Get-LiteGpuSnapshot {
    $result = @{ Available=$false; Adapters=@(); Processes=@(); TotalDedicated=0; TotalShared=0; Errors=@() }

    # 1. Adapter-Infos via CIM (Win32_VideoController) - schnell, keine Kompilierung
    $adapters = @()
    try {
        $cimAdapters = Get-CimInstance -ClassName Win32_VideoController -ErrorAction Stop
        foreach ($c in $cimAdapters) {
            $vendor = 'Unbekannt'
            $name = [string]$c.Name
            if ($name -match 'AMD|Radeon|ATI ') { $vendor = 'AMD' }
            elseif ($name -match 'NVIDIA|GeForce|RTX|GTX|Quadro|Tesla') { $vendor = 'NVIDIA' }
            elseif ($name -match 'Intel|Arc|Iris|UHD Graphics') { $vendor = 'Intel' }
            elseif ($name -match 'Microsoft|Basic Render') { $vendor = 'Microsoft' }
            $isSoft = ($vendor -eq 'Microsoft')
            $total = 0
            if ($c.AdapterRAM) { $total = [int64]$c.AdapterRAM }
            # Registry Fallback für qwMemorySize
            if ($total -eq 0) {
                try {
                    $pnp = $c.PNPDeviceID
                    if ($pnp) {
                        $regPath = "HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}"
                        $subs = Get-ChildItem -LiteralPath $regPath -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^\d{4}$' }
                        foreach ($sub in $subs) {
                            $prop = Get-ItemProperty -LiteralPath $sub.PSPath -ErrorAction SilentlyContinue
                            if ($prop.MatchingDeviceId -and $prop.MatchingDeviceId -eq $pnp -and $prop.'HardwareInformation.qwMemorySize') {
                                $total = [int64]$prop.'HardwareInformation.qwMemorySize'
                                break
                            }
                        }
                    }
                } catch {}
            }
            $adapters += @{
                Name = $name; Vendor = $vendor; IsSoftware = $isSoft
                DedicatedTotalBytes = $total; SharedTotalBytes = 0; LuidKey = ""
            }
        }
    } catch { $result.Errors += "CIM Adapter: $($_.Exception.Message)" }

    # 2. GPU Process Memory via Get-Counter (schnell)
    $procMap = @{}
    try {
        $counters = Get-Counter -Counter '\GPU Process Memory(*)\Dedicated Usage', '\GPU Process Memory(*)\Shared Usage' -MaxSamples 1 -ErrorAction Stop
        $samples = $counters[-1].CounterSamples
        foreach ($s in $samples) {
            if ($s.InstanceName -match 'pid_(\d+)_luid_(0x[0-9a-f]+_0x[0-9a-f]+)_phys_(\d+)') {
                $procId = [int]$matches[1]
                $luid = $matches[2].ToLowerInvariant()
                $val = [int64][math]::Round([double]$s.CookedValue)
                $key = "$procId|$luid"
                if (-not $procMap.ContainsKey($key)) { $procMap[$key] = @{ PID=$procId; Luid=$luid; Dedicated=0; Shared=0 } }
                if ($s.Path -like '*Dedicated Usage*') { $procMap[$key].Dedicated = $val }
                elseif ($s.Path -like '*Shared Usage*') { $procMap[$key].Shared = $val }
            }
        }
    } catch { $result.Errors += "Get-Counter Process: $($_.Exception.Message)" }

    # 3. GPU Adapter Memory via Get-Counter
    $adpMap = @{}
    try {
        $counters = Get-Counter -Counter @(
            '\GPU Adapter Memory(*)\Dedicated Usage'
            '\GPU Adapter Memory(*)\Shared Usage'
        ) -MaxSamples 1 -ErrorAction Stop
        $samples = $counters[-1].CounterSamples
        foreach ($s in $samples) {
            if ($s.InstanceName -match 'luid_(0x[0-9a-f]+_0x[0-9a-f]+)_phys_(\d+)') {
                $luid = $matches[1].ToLowerInvariant()
                $val = [int64][math]::Round([double]$s.CookedValue)
                if (-not $adpMap.ContainsKey($luid)) { $adpMap[$luid] = @{ Dedicated=0; Shared=0 } }
                if ($s.Path -like '*Dedicated Usage*') { $adpMap[$luid].Dedicated = $val }
                elseif ($s.Path -like '*Shared Usage*') { $adpMap[$luid].Shared = $val }
            }
        }
    } catch { $result.Errors += "Get-Counter Adapter: $($_.Exception.Message)" }

    # Prozesse zu Process-Objekten auflösen & filtern
    $currentSession = -1
    try { $currentSession = (Get-Process -Id $PID).SessionId } catch {}
    $ownPid = $PID

    $processList = @()
    foreach ($key in $procMap.Keys) {
        $p = $procMap[$key]
        if ($p.PID -le 0 -or $p.PID -eq $ownPid) { continue }
        $procObj = $null
        try { $procObj = Get-Process -Id $p.PID -ErrorAction Stop } catch { continue }
        if ($procObj.SessionId -ne $currentSession) { continue }
        $pname = $procObj.ProcessName
        if (Test-LiteProtected $pname) { continue }
        if (Test-LiteGame $pname) { continue }
        $cat = Get-LiteCategory $pname
        if (-not $cat) { continue }  # nur erlaubte Kategorien

        $ded = [int64]$p.Dedicated
        $shr = [int64]$p.Shared
        $tot = $ded + $shr
        if ($tot -lt 10MB) { continue }  # Mindestschwelle 10 MB

        $wintitle = ''
        try { $wintitle = $procObj.MainWindowTitle } catch {}
        $st = $null
        try { $st = $procObj.StartTime } catch {}

        $processList += @{
            PID = $p.PID; Name = $pname; DisplayName = $pname; Category = $cat
            Dedicated = $ded; Shared = $shr; Total = $tot
            HasWindow = ($procObj.MainWindowHandle -ne 0)
            WindowTitle = $wintitle; StartTime = $st; SessionId = $procObj.SessionId
        }
    }


    # Adapter-Summen bilden (vereinfacht: gesamt aus Get-Counter, pro Adapter aus CIM total)
    $totalDed = 0; $totalShr = 0
    $adapterList = @()
    foreach ($a in $adapters) {
        if ($a.IsSoftware) { continue }
        # Da wir keine LUID haben, nutzen wir die Prozesssumme als Approximation
        $dedUsed = 0; $shrUsed = 0
        if ($processList.Count -gt 0) {
            foreach ($proc in $processList) {
                $dedUsed += [int64]$proc.Dedicated
                $shrUsed += [int64]$proc.Shared
            }
        }
        $free = $null
        if ($a.DedicatedTotalBytes -gt 0) {
            $f = $a.DedicatedTotalBytes - $dedUsed
            if ($f -lt 0) { $f = 0 }
            $free = [int64]$f
        }
        $adapterList += @{
            Name = $a.Name; Vendor = $a.Vendor; IsSoftware = $false
            DedicatedTotalBytes = $a.DedicatedTotalBytes; DedicatedUsedBytes = $dedUsed
            DedicatedFreeBytes = $free; SharedUsedBytes = $shrUsed; SharedTotalBytes = $a.SharedTotalBytes
        }
        $totalDed += $dedUsed
        $totalShr += $shrUsed
    }

    $result.Available = $true
    $result.Adapters = $adapterList
    $result.Processes = $processList
    $result.TotalDedicated = $totalDed
    $result.TotalShared = $totalShr
    return $result
}

# -----------------------------------------------------------------------------
# Prozess-Schließen (vereinfacht, direkt)
# -----------------------------------------------------------------------------
function Close-LiteProcesses {
    param($Entries)
    $closed = @()
    $remaining = @()

    foreach ($e in $Entries) {
        $proc = $null
        try { $proc = Get-Process -Id $e.PID -ErrorAction Stop } catch { continue }
        # Re-Validierung
        if ($proc.StartTime -ne $e.StartTime) { continue }
        if ($proc.SessionId -ne $e.SessionId) { continue }
        if (Test-LiteProtected $proc.ProcessName) { continue }
        if (Test-LiteGame $proc.ProcessName) { continue }

        try {
            if ($proc.MainWindowHandle -ne 0) {
                $proc.CloseMainWindow() | Out-Null
                $closed += @{ PID=$e.PID; Name=$e.Name; Method='Regulaer'; Dedicated=$e.Dedicated; Shared=$e.Shared }
            } else {
                $remaining += $e
            }
        } catch { $remaining += $e }
    }

    # Warten auf reguläres Beenden
    $timeout = 8
    for ($i=0; $i -lt $timeout; $i++) {
        $still = @()
        foreach ($e in $remaining) {
            $p = Get-Process -Id $e.PID -ErrorAction SilentlyContinue
            if ($p -and $p.StartTime -eq $e.StartTime) { $still += $e }
        }
        if ($still.Count -eq 0) { break }
        $remaining = $still
        Start-Sleep -Seconds 1
    }

    # Erzwingen für Rest
    $forceClosed = @()
    foreach ($e in $remaining) {
        $proc = Get-Process -Id $e.PID -ErrorAction SilentlyContinue
        if (-not $proc -or $proc.StartTime -ne $e.StartTime) { continue }
        if (Test-LiteProtected $proc.ProcessName) { continue }
        if (Test-LiteGame $proc.ProcessName) { continue }
        try {
            Stop-Process -Id $proc.Id -Force -ErrorAction Stop
            $forceClosed += @{ PID=$e.PID; Name=$e.Name; Method='Erzwungen'; Dedicated=$e.Dedicated; Shared=$e.Shared }
        } catch { }
    }
    $closed += $forceClosed
    return @{ Closed=$closed; ForceCount=$forceClosed.Count }
}

# -----------------------------------------------------------------------------
# HAUPTABLAUF
# -----------------------------------------------------------------------------
Write-Host ''
Write-Host '==============================================' -ForegroundColor Cyan
Write-Host '     VRAM-CleanStar Lite  -  One-Click Boost' -ForegroundColor Cyan
Write-Host '==============================================' -ForegroundColor Cyan
Write-Host ''

# VORHER
Write-LiteInfo 'Ermittle GPU-Speicher...'
$before = Get-LiteGpuSnapshot
if (-not $before.Available) {
    Write-LiteWarn 'Keine GPU-Daten verfuegbar.'
    foreach ($err in $before.Errors) { Write-LiteWarn "  $err" }
    exit 2
}

Write-LiteInfo ("GPU: {0} Adapter(s) | VRAM belegt: {1} MB | Shared: {2} MB" -f $before.Adapters.Count, (Format-LiteMB $before.TotalDedicated 0), (Format-LiteMB $before.TotalShared 0))
foreach ($a in $before.Adapters) {
    $pct = if ($a.DedicatedTotalBytes -gt 0) { [math]::Round(($a.DedicatedUsedBytes / $a.DedicatedTotalBytes) * 100, 1) } else { 0 }
    Write-LiteInfo ("  - {0} ({1}): {2} MB / {3} MB ({4}%)" -f $a.Name, $a.Vendor, (Format-LiteMB $a.DedicatedUsedBytes 0), (Format-LiteMB $a.DedicatedTotalBytes 0), $pct)
}

# KANDIDATEN
$candidates = $before.Processes
if ($candidates.Count -eq 0) {
    Write-LiteOk 'Keine bereinigungswuerdigen Programme gefunden.'
    exit 0
}

$estDed = 0; $estShr = 0
foreach ($c in $candidates) { $estDed += [int64]$c.Dedicated; $estShr += [int64]$c.Shared }
Write-Host ''
Write-LiteWarn ("Gefunden: {0} Prozess(e) - ca. {1} MB dediziert + {2} MB Shared" -f $candidates.Count, (Format-LiteMB $estDed 1), (Format-LiteMB $estShr 1))
foreach ($c in $candidates) {
    Write-LiteInfo ("  - {0} (PID {1}): {2} MB ded. + {3} MB Shared [{4}]" -f $c.DisplayName, $c.PID, (Format-LiteMB $c.Dedicated 1), (Format-LiteMB $c.Shared 1), $c.Category)
}

# EINZIGE FRAGE
Write-Host ''
$confirm = Read-LiteConfirm -Prompt 'Moechtest du jetzt VRAM wiederherstellen lassen (boosten)?' -DefaultYes $false
if (-not $confirm) {
    Write-LiteInfo 'Abgebrochen.'
    exit 0
}

# BEREINIGUNG
Write-LiteSection 'Bereinigung laeuft...'
$closeResult = Close-LiteProcesses -Entries $candidates
$closed = $closeResult.Closed
$forceCount = $closeResult.ForceCount

if ($closed.Count -gt 0) {
    Write-LiteOk ("Geschlossen: {0} Prozess(e) (davon {1} erzwungen)" -f $closed.Count, $forceCount)
    foreach ($c in $closed) {
        Write-LiteInfo ("  - {0} (PID {1}) [{2}]" -f $c.Name, $c.PID, $c.Method)
    }
} else {
    Write-LiteWarn 'Keine Prozesse geschlossen.'
}

# NACHHER (kurze Settle-Zeit)
Start-Sleep -Milliseconds 500
Write-LiteInfo 'Messe nach...'
$after = Get-LiteGpuSnapshot

# VERGLEICH
Write-Host ''
Write-LiteSection 'Ergebnis: Vorher / Nachher'
Write-Host ("  Vorher : {0} MB dediziert + {1} MB Shared" -f (Format-LiteMB $before.TotalDedicated 1), (Format-LiteMB $before.TotalShared 1))
Write-Host ("  Nachher: {0} MB dediziert + {1} MB Shared" -f (Format-LiteMB $after.TotalDedicated 1), (Format-LiteMB $after.TotalShared 1))

$deltaDed = $before.TotalDedicated - $after.TotalDedicated
$deltaShr = $before.TotalShared - $after.TotalShared
if ($deltaDed -gt 0) { Write-LiteOk ("  VRAM freigegeben (gemessen): {0} MB dediziert + {1} MB Shared" -f (Format-LiteMB $deltaDed 1), (Format-LiteMB $deltaShr 1)) }
elseif ($deltaDed -lt 0) { Write-LiteWarn ("  VRAM zusaetzlich belegt: {0} MB dediziert" -f (Format-LiteMB ([math]::Abs($deltaDed)) 1)) }
else { Write-LiteInfo '  Keine messbare Veraenderung.' }

$estFreedDed = 0; $estFreedShr = 0
foreach ($c in $closed) { $estFreedDed += [int64]$c.Dedicated; $estFreedShr += [int64]$c.Shared }
Write-Host ("  Geschaetzt durch geschlossene Prozesse: {0} MB ded. + {1} MB Shared" -f (Format-LiteMB $estFreedDed 1), (Format-LiteMB $estFreedShr 1))

Write-Host ''
Write-LiteOk 'Fertig.'
exit 0