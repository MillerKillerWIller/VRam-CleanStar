<#
.SYNOPSIS
    VRAM-CleanStar Lite-Mini - beendet nur ungeschuetzte Prozesse mit nachgewiesenem VRAM-Bezug.

.DESCRIPTION
    Allowlist-/Protect-List-Prinzip:
      - Geschuetzte Prozesse stehen als eingebetteter Regelblock direkt in
        diesem Skript (Single Source of Truth, Wildcards, Regex, Pfadregeln,
        im Skript editierbar, keine externe Datei noetig).
      - Zusaetzlich immer geschuetzt: eigener Prozess + Parent-Kette, Session 0,
        fremde Sessions, SYSTEM-/Dienstkonten, Prozesse unter %SystemRoot%,
        \SystemApps\, Prozesse mit nicht lesbarem Pfad oder unbekanntem Besitzer.
      - Kandidaten sind NUR Prozesse mit dediziertem VRAM >= -MinMB laut
        WDDM-GPU-Prozess-Countern (alle Hersteller) oder optional nvidia-smi.
      - Kein pauschaler Kill, kein taskkill /T /F. Prozesse werden als App-Familie
        (gleiche EXE, Wurzelprozess = Hauptfenster) behandelt: WDDM bucht VRAM oft
        nur beim GPU-Kind (--type=gpu-process), waehrend das Fenster im Wurzelprozess
        laeuft. Erst CloseMainWindow am Wurzelprozess, danach optional ganze Familie
        per Stop-Process -Force nach Wartezeit, ausser -NoForce.

.PARAMETER DryRun
    Aliase: -DryRun, --dry-run, -WhatIf, -ListOnly. Nur anzeigen, nichts beenden.

.PARAMETER NoForce
    Nie erzwungen beenden; nur CloseMainWindow.

.PARAMETER MinMB <int>
    Mindest-VRAM in MB fuer Kandidaten (Standard 20).

.PARAMETER GracefulWaitSec <int>
    Wartezeit nach CloseMainWindow vor Force (Standard 5).

.PARAMETER LogPath <pfad>
    Standard: %TEMP%\vram-cleanstar-mini_<yyyyMMdd-HHmmss>.log

.NOTES
    Kompatibel mit Windows PowerShell 5.1 und PowerShell 7 (Windows), keine externen Abhaengigkeiten.
    Exitcodes: 0 = OK (auch Dry-Run/Abbruch/keine Kandidaten), 1 = Konfig-/Argumentfehler,
               2 = keine VRAM-Datenquelle verfuegbar (es wird nichts beendet).

    Annahmen / Hardware-Grenzen:
      - Hauptquelle: WDDM "GPU Process Memory\Dedicated Usage" (Windows 10 1709+ / Windows 11)
        fuer NVIDIA, AMD und Intel. Es wird nur dedizierter VRAM gezaehlt, kein Shared Memory.
      - nvidia-smi ist optional und nur auf NVIDIA-Systemen vorhanden. Abgefragt werden
        Compute-PIDs (--query-compute-apps) und - falls der Treiber es unterstuetzt -
        Graphics-PIDs (--query-graphics-apps). Werte ergaenzen WDDM (Maximum je PID).
      - AMD/Intel: keine Hersteller-CLI notwendig; ohne WDDM-Counter (alte Treiber,
        deaktivierte Zaehler) und ohne nvidia-smi wird ohne Beenden abgebrochen (Exitcode 2).
      - Ohne Admin sind Pfad/Besitzer erhoeht laufender Prozesse oft nicht lesbar -> geschuetzt.
      - "Freigegeben" ist die Snapshot-Summe der geschlossenen Prozesse, keine Nachmessung.
#>

#Requires -Version 5.1

# ============================================================================
# Logging
# ============================================================================
$script:LogFile = $null
$script:Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Write-LogRaw {
    param([string]$Level, [string]$Message)
    $stamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $line = "{0} [{1}] {2}" -f $stamp, $Level, $Message
    if ($script:LogFile) {
        try { [System.IO.File]::AppendAllText($script:LogFile, $line + "`r`n", $script:Utf8NoBom) } catch { }
    }
    return $line
}

function Write-ProcLog {
    param(
        [string]$Level,
        [int]$ProcId,
        [string]$Name,
        [string]$VramMB,
        [string]$Status,
        [string]$Reason = '',
        [string]$Extra = ''
    )
    $msg = "pid={0} name=`"{1}`" vramMB={2} status={3}" -f $ProcId, $Name, $VramMB, $Status
    if (-not [string]::IsNullOrWhiteSpace($Reason)) {
        $r = ($Reason -replace '\s+', ' ').Trim()
        $msg += " reason=`"{0}`"" -f $r
    }
    if (-not [string]::IsNullOrWhiteSpace($Extra)) {
        $msg += ' ' + (($Extra -replace '\s+', ' ').Trim())
    }
    [void](Write-LogRaw -Level $Level -Message $msg)
}

# ============================================================================
# Argumente (manuell: PS 5.1/7-kompatibel, -Param und --param)
# ============================================================================
$DryRun = $false
$NoForce = $false
$MinMB = 20
$GracefulWaitSec = 5
$LogPath = $null
$ShowHelp = $false

$argv = @($args)
for ($i = 0; $i -lt $argv.Count; $i++) {
    $a = ([string]$argv[$i]).Trim()
    $al = $a.ToLowerInvariant()
    if ($al -in @('-dryrun', '--dry-run', '-whatif', '-listonly')) {
        $DryRun = $true
    } elseif ($al -in @('-noforce', '--no-force')) {
        $NoForce = $true
    } elseif ($al -in @('-help', '--help', '-h', '/?')) {
        $ShowHelp = $true
    } elseif ($al -in @('-minmb', '--min-mb')) {
        if ($i + 1 -ge $argv.Count) { Write-Host 'Fehler: -MinMB braucht einen Wert.' -ForegroundColor Red; exit 1 }
        $i++; $tmpInt = 0
        if (-not [int]::TryParse([string]$argv[$i], [ref]$tmpInt) -or $tmpInt -lt 0) {
            Write-Host 'Fehler: -MinMB Wert ist ungueltig (>= 0 noetig).' -ForegroundColor Red; exit 1
        }
        $MinMB = $tmpInt
    } elseif ($al -in @('-gracefulwaitsec', '--graceful-wait-sec')) {
        if ($i + 1 -ge $argv.Count) { Write-Host 'Fehler: -GracefulWaitSec braucht einen Wert.' -ForegroundColor Red; exit 1 }
        $i++; $tmpInt = 0
        if (-not [int]::TryParse([string]$argv[$i], [ref]$tmpInt) -or $tmpInt -lt 0) {
            Write-Host 'Fehler: -GracefulWaitSec Wert ist ungueltig (>= 0 noetig).' -ForegroundColor Red; exit 1
        }
        $GracefulWaitSec = $tmpInt
    } elseif ($al -in @('-logpath', '--log-path')) {
        if ($i + 1 -ge $argv.Count) { Write-Host 'Fehler: -LogPath braucht einen Pfad.' -ForegroundColor Red; exit 1 }
        $i++; $LogPath = [string]$argv[$i]
    } else {
        Write-Host ("Warnung: Unbekanntes Argument '{0}' (siehe -Help)." -f $a) -ForegroundColor Yellow
    }
}

if ($ShowHelp) {
    Write-Host @'
VRAM-CleanStar Lite-Mini (PowerShell 5.1 / 7, Windows)

Aufruf:
  VRAM-CleanStar-Lite-Mini.bat [Optionen]
  powershell -NoProfile -ExecutionPolicy Bypass -File VRAM-CleanStar-Lite-Mini.ps1 [Optionen]

Optionen:
  -DryRun | --dry-run | -WhatIf | -ListOnly   Nur anzeigen, nichts beenden
  -NoForce | --no-force                       Nie erzwungen beenden (nur CloseMainWindow)
  -MinMB <n> | --min-mb <n>                   VRAM-Schwelle in MB (Standard 20)
  -GracefulWaitSec <n> | --graceful-wait-sec  Wartezeit nach CloseMainWindow (Standard 5)
  -LogPath <pfad> | --log-path <pfad>         Eigene Logdatei
  -Help | --help                              Diese Hilfe

Exitcodes: 0 = OK, 1 = Konfig-/Argumentfehler, 2 = keine VRAM-Datenquelle.
'@
    exit 0
}

# ============================================================================
# Logdatei vorbereiten
# ============================================================================
if ([string]::IsNullOrWhiteSpace($LogPath)) {
    $LogPath = Join-Path $env:TEMP ("vram-cleanstar-mini_{0}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
}
try {
    $logDir = Split-Path -Parent $LogPath
    if (-not [string]::IsNullOrWhiteSpace($logDir) -and -not (Test-Path -LiteralPath $logDir)) {
        [void](New-Item -ItemType Directory -Path $logDir -Force -ErrorAction Stop)
    }
    [System.IO.File]::AppendAllText($LogPath, '', $script:Utf8NoBom)
    $script:LogFile = $LogPath
} catch {
    Write-Host ("Warnung: Logdatei '{0}' nicht schreibbar: {1}" -f $LogPath, $_.Exception.Message) -ForegroundColor Yellow
    $script:LogFile = $null
}

# ============================================================================
# Admin / Session
# ============================================================================
$isAdmin = $false
try {
    $principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    $isAdmin = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
} catch { }

$mySession = -1
try { $mySession = [int](Get-Process -Id $PID -ErrorAction Stop).SessionId } catch { }

# ============================================================================
# Protect-Regeln (fest eingebettet, Single Source of Truth, fail-closed)
# ============================================================================
# Hier direkt editierbar. Format der Regelzeilen:
#   name                     exakter Prozessname ohne .exe (z.B. dwm)
#   muster* / *muster / a?b  Wildcard auf Prozessname (* = beliebig, ? = 1 Zeichen)
#   regex:<ausdruck>         freier .NET-Regex auf Prozessname ohne .exe
#                            (nicht automatisch verankert -> ^...$ selbst setzen)
#   path:<muster>            Wildcard auf den vollstaendigen EXE-Pfad
#   path:regex:<ausdruck>    freier .NET-Regex auf den vollstaendigen EXE-Pfad
#   %SystemRoot% etc.        werden in path:-Regeln als Umgebungsvariablen expandiert
# Zeilen mit # und Kommentare am Zeilenende ("  # ...") sind Kommentare.
$ProtectRulesText = @'
# ============================================================================
# Protect-Regeln - fest eingebettet in VRAM-CleanStar-Lite-Mini.ps1
# ============================================================================
# Geschuetzte Prozesse werden NIE beendet. Alles andere ist nur dann Kandidat,
# wenn es laut WDDM-Countern (oder nvidia-smi) relevanten dedizierten VRAM nutzt.
# Enthaelt dieser Block keine Regel, bricht das Skript ab (fail-closed).
#
# Zusaetzlich immer geschuetzt (im Skript fest verdrahtet, nicht abschaltbar):
#   eigener Prozess + Parent-Kette, Session 0, fremde Sessions, SYSTEM-/Dienstkonten,
#   Prozesse unter %SystemRoot%, \SystemApps\, Prozesse mit nicht
#   lesbarem Pfad oder unbekanntem Besitzer.
# ============================================================================


# ---------------------------------------------------------------------------
# 1) Windows-Kern / Session / Desktop / Shell
# ---------------------------------------------------------------------------
system
registry
memory compression
secure system
idle
smss
csrss
wininit
services
lsass
lsaiso
winlogon
fontdrvhost
dwm
sihost
taskhostw
taskhostex
taskhost
explorer
startmenuexperiencehost
shellexperiencehost
searchhost
searchapp
searchindexer
searchprotocolhost
searchfilterhost
runtimebroker
applicationframehost
wmiprvse
spoolsv
audiodg
ctfmon
conhost
dllhost
dashost
taskmgr
userinit
logonui
consent
widgets
widgetservice
textinputhost
systemsettings
lockapp
backgroundtaskhost
comppkgsrv
smartscreen
shellhost
svchost
wudfhost
wudfcompanionhost

# --- Eigene Konsole / Skript-Hosts (nicht abschiessen) ---
cmd
powershell
powershell_ise
pwsh
windowsterminal
openconsole


# ---------------------------------------------------------------------------
# 2) Sicherheit / Defender / Windows-Wartung
# ---------------------------------------------------------------------------
securityhealthhost
securityhealthservice
securityhealthsystray
securityhealthui
sechealthui
msmpeng
nissrv
sense
mssense
mpdefendercoreservice
mpcmdrun
mpcopyaccelerator
sgrmbroker
wsc_proxy
trustedinstaller
tiworker
mousocoreworker
usoclient
waasmedicsvc
waasmedicagent
wuauclt
sppextcomobj
sppsvc
compattelrunner
devicecensus
wmiaprv
winmgmt
msiexec
unsecapp


# ---------------------------------------------------------------------------
# 3) Xbox Game Bar / Overlays von Windows
# ---------------------------------------------------------------------------
gamebar
gamebarftserver
xboxgamebarwidgets
gamebarpresencewriter


# ---------------------------------------------------------------------------
# 4) Anti-Cheat (niemals beenden, sonst brechen laufende Spiele ab)
# ---------------------------------------------------------------------------
easyanticheat*
beservice
beclient*
vgc
vgtray


# ---------------------------------------------------------------------------
# 5) Audio-/Eingabe-/Geraetetreiber
# ---------------------------------------------------------------------------
rtkaudioservice64
rtkauduservice64
rtkaudiouniversalservice
nahimicservice
nahimicsvc32
nahimicsvc64
nahimic
amdnoisesuppression
amdexternaleventsclient
syntpenh
syntpenhservice
syntphelper
etdctrl
etdservice
apntex
apoint
setpoint


# ---------------------------------------------------------------------------
# 6) Grafiktreiber / Hersteller-Services + Tray/Control-Panel (konfigurierbar)
#    Diese Zeilen sind der Standard-Schutz fuer NVIDIA/AMD/Intel-Treiber.
#    Wenn GPU-Tray/Control-Panel-Prozesse (z.B. Radeon Software, NVIDIA App)
#    mitgeschlossen werden sollen: passende Zeile entfernen oder mit # auskommentieren.
# ---------------------------------------------------------------------------
regex:^(amd|atie|radeon)
regex:^nv(container|display|sphelper|telemetry|backend|profileupdater|overlay|share|web helper|app|camera|topps|node|ngx|ofr|fvs|drs)
regex:^nvidia
regex:^(igfx|intel.*graphics|intelcphdcpsvc|inteldisplay|intel\(r\) ?graphics)
regex:^(rtk|realtek)
regex:^(syntp|etd|elan|setpoint|apntex|apoint)
regex:^wudf


# ---------------------------------------------------------------------------
# 7) Spiele / Game-Launcher-Pfade (Spiele werden nie beendet)
#    Wildcards gelten fuer den kompletten EXE-Pfad, Gross-/Kleinschreibung egal.
# ---------------------------------------------------------------------------
path:*\steamapps\common\*
path:*\epic games\*
path:*\gog games\*
path:*\gog galaxy\games\*
path:*\ubisoft game launcher\games\*
path:*\ea games\*
path:*\xboxgames\*
path:*\riot games\*
path:*\battle.net\*
path:*\amazon games\*
path:*\rockstar games\*
path:*\bethesda.net launcher\games\*
path:*\itch\apps\*
path:*\itch\games\*
path:*\games\*

# Unreal-Engine-Spiel-Binaries (z.B. FortniteClient-Win64-Shipping.exe)
*-win64-shipping
*-win32-shipping

# Bekannte Spiele/Launcher-Prozessnamen (zusaetzlich zu den Pfadregeln oben)
regex:^(cs2|valorant|valorant-win64-shipping|cyberpunk2077|gta5|gta5_enhanced|gtav|rdr2|eldenring|league of legends|dota2|fortniteclient-win64-shipping|fortniteclient-win64-shipping-eac|escapefromtarkov|starfield|baldursgate3|bg3|bg3_dx11|helldivers2|aion2|civ3conquests|civ3conquests-unmodded|overwatch|destiny2|warframe|r5apex|witcher3|hogwartslegacy|re4|residentevil4|monsterhunterworld|monsterhunterrise|mhwilds|fivem|rustclient|dayz|ark|arksa|arkshooterclient|rainbowsix|rainbowsix_dx11|r6|siege|thefinals|thefinals_win64_shipping|marvelrivals|marvelrivals-win64-shipping|deltaforceclient-win64-shipping|oncehuman|oncehuman-win64-shipping|spacemarine2|blackmythwukong|blackmythwukong-win64-shipping|poe2|pathofexile|pathofexile2|pathofexilesteam|diablo iv|diabloiv|worldofwarcraft|wow|wowclassic|d2r|hearthstone|leagueclient|leagueclientux|leagueclientuxrender)$
'@

$script:NameRules = New-Object System.Collections.ArrayList
$script:PathRules = New-Object System.Collections.ArrayList

function ConvertTo-WildcardPattern {
    param([string]$Pattern)
    $escaped = [regex]::Escape($Pattern)
    $escaped = $escaped -replace '\\\*', '.*'
    $escaped = $escaped -replace '\\\?', '.'
    return '^' + $escaped + '$'
}

function Add-ProtectRule {
    param([string]$Pattern, [string]$Kind)
    $p = $Pattern.Trim()
    if ($p.Length -eq 0) { return }
    $expr = $null
    if ($p -match '^(?i)regex:(.+)$') {
        $expr = $Matches[1]
    } else {
        $expr = ConvertTo-WildcardPattern -Pattern $p
    }
    $rx = [System.Text.RegularExpressions.Regex]::new($expr, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if ($Kind -eq 'path') { [void]$script:PathRules.Add($rx) } else { [void]$script:NameRules.Add($rx) }
}

$protectLoadError = $null
try {
    foreach ($raw in ($ProtectRulesText -split "\r?\n")) {
        $line = ([string]$raw).Trim()
        if ($line.Length -eq 0 -or $line.StartsWith('#')) { continue }
        $line = ($line -replace '\s+#.*$', '').Trim()
        if ($line.Length -eq 0) { continue }
        if ($line -match '^(?i)path:(.+)$') {
            Add-ProtectRule -Pattern $Matches[1] -Kind 'path'
        } else {
            Add-ProtectRule -Pattern $line -Kind 'name'
        }
    }
    if (($script:NameRules.Count + $script:PathRules.Count) -eq 0) {
        $protectLoadError = 'Eingebettete Protect-Regeln enthalten keine Regeln.'
    }
} catch {
    $protectLoadError = "Eingebettete Protect-Regeln fehlerhaft: $($_.Exception.Message)"
}

if ($protectLoadError) {
    [void](Write-LogRaw -Level 'ERROR' -Message $protectLoadError)
    Write-Host $protectLoadError -ForegroundColor Red
    Write-Host 'Abbruch (fail-closed): Es wird nichts beendet.' -ForegroundColor Red
    exit 1
}

# ============================================================================
# Schutzpruefungen
# ============================================================================
function Test-NameProtected {
    param([string]$NameKey)
    if ([string]::IsNullOrWhiteSpace($NameKey)) { return $false }
    foreach ($rx in $script:NameRules) {
        if ($rx.IsMatch($NameKey) -or $rx.IsMatch($NameKey + '.exe')) { return $true }
    }
    return $false
}

function Test-PathProtectedByList {
    param([string]$FullPath)
    if ([string]::IsNullOrWhiteSpace($FullPath)) { return $false }
    $p = $FullPath
    try { $p = [Environment]::ExpandEnvironmentVariables($FullPath) } catch { }
    foreach ($rx in $script:PathRules) {
        if ($rx.IsMatch($p)) { return $true }
    }
    return $false
}

function Test-UnderSystemPath {
    param([string]$FullPath)
    if ([string]::IsNullOrWhiteSpace($FullPath)) { return $true }
    $p = $FullPath
    try { $p = [Environment]::ExpandEnvironmentVariables($FullPath) } catch { }
    if (-not [string]::IsNullOrWhiteSpace($env:SystemRoot)) {
        $prefix = $env:SystemRoot.TrimEnd('\') + '\'
        if ($p.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    if ($p -match '(?i)\\SystemApps\\') { return $true }
    return $false
}

function Get-OwnChainIds {
    $set = @{}
    $cur = $PID
    for ($depth = 0; $depth -lt 64; $depth++) {
        if ($cur -le 0 -or $set.ContainsKey($cur)) { break }
        $set[$cur] = $true
        try {
            $wp = Get-CimInstance -ClassName Win32_Process -Filter ("ProcessId={0}" -f $cur) -ErrorAction Stop
            if ($null -eq $wp) { break }
            $cur = [int]$wp.ParentProcessId
        } catch { break }
    }
    return $set
}

# --- App-Familien: Prozesse gleicher EXE (z.B. Chromium/Electron: Hauptprozess
#     + GPU-/Renderer-Kinder). WDDM bucht VRAM oft nur beim GPU-Kind; beendet
#     werden muss die ganze Familie ueber den Wurzelprozess mit dem Fenster. ---
function Get-ProcessTable {
    $byId = @{}
    try {
        foreach ($p in @(Get-CimInstance -ClassName Win32_Process -ErrorAction Stop)) {
            $procId = [int]$p.ProcessId
            $exe = [string]$p.ExecutablePath
            if ([string]::IsNullOrWhiteSpace($exe)) { $exe = $null }
            $byId[$procId] = [pscustomobject]@{
                Id        = $procId
                ParentId  = [int]$p.ParentProcessId
                Name      = [string]$p.Name
                ExePath   = $exe
                SessionId = [int]$p.SessionId
            }
        }
    } catch { return @{} }
    return $byId
}

function Test-SameApp {
    param($A, $B)
    if ($null -eq $A -or $null -eq $B) { return $false }
    if (-not [string]::IsNullOrWhiteSpace($A.ExePath) -and -not [string]::IsNullOrWhiteSpace($B.ExePath)) {
        return [string]::Equals($A.ExePath, $B.ExePath, [System.StringComparison]::OrdinalIgnoreCase)
    }
    return [string]::Equals($A.Name, $B.Name, [System.StringComparison]::OrdinalIgnoreCase)
}

function Get-AppFamilyInfo {
    param([hashtable]$Table, [int]$ProcId)
    $cur = $ProcId
    $seen = @{}
    while ($true) {
        if ($seen.ContainsKey($cur)) { break }
        $seen[$cur] = $true
        if (-not $Table.ContainsKey($cur)) { break }
        $me = $Table[$cur]
        $parId = [int]$me.ParentId
        if ($parId -le 0 -or -not $Table.ContainsKey($parId)) { break }
        if (-not (Test-SameApp -A $me -B $Table[$parId])) { break }
        $cur = $parId
    }
    $rootId = $cur
    if (-not $Table.ContainsKey($rootId)) {
        return @{ RootPid = $ProcId; MemberPids = @($ProcId) }
    }
    $rootProc = $Table[$rootId]
    $members = New-Object System.Collections.ArrayList
    $inSet = @{}
    $queue = New-Object System.Collections.Queue
    $queue.Enqueue($rootId)
    while ($queue.Count -gt 0) {
        $id = [int]$queue.Dequeue()
        if ($inSet.ContainsKey($id)) { continue }
        if (-not $Table.ContainsKey($id)) { continue }
        $mine = $Table[$id]
        if ($id -ne $rootId -and -not (Test-SameApp -A $mine -B $rootProc)) { continue }
        $inSet[$id] = $true
        [void]$members.Add($id)
        foreach ($k in @($Table.Keys)) {
            $cand = $Table[$k]
            if ([int]$cand.ParentId -eq $id -and -not $inSet.ContainsKey([int]$cand.Id)) {
                if (Test-SameApp -A $cand -B $rootProc) { $queue.Enqueue([int]$cand.Id) }
            }
        }
    }
    return @{ RootPid = $rootId; MemberPids = @($members) }
}

function Stop-AppFamily {
    param([int]$RootPid)
    $table = Get-ProcessTable
    $ids = New-Object System.Collections.ArrayList
    if ($table.ContainsKey($RootPid)) {
        $fam = Get-AppFamilyInfo -Table $table -ProcId $RootPid
        # Wurzel zuerst beenden, damit GPU-/Renderer-Kinder nicht neu starten
        [void]$ids.Add($RootPid)
        foreach ($mid in @($fam.MemberPids)) {
            if ([int]$mid -ne $RootPid) { [void]$ids.Add([int]$mid) }
        }
    } else {
        [void]$ids.Add($RootPid)
    }
    $errors = New-Object System.Collections.ArrayList
    foreach ($id in $ids) {
        if ($null -eq (Get-Process -Id $id -ErrorAction SilentlyContinue)) { continue }
        try {
            Stop-Process -Id $id -Force -ErrorAction Stop
        } catch {
            if ($null -ne (Get-Process -Id $id -ErrorAction SilentlyContinue)) {
                [void]$errors.Add(("{0}:{1}" -f $id, (($_.Exception.Message -replace '\s+', ' ').Trim())))
            }
        }
    }
    Start-Sleep -Milliseconds 350
    $alive = New-Object System.Collections.ArrayList
    foreach ($id in $ids) {
        if ($null -ne (Get-Process -Id $id -ErrorAction SilentlyContinue)) { [void]$alive.Add([int]$id) }
    }
    return @{ Errors = @($errors); AlivePids = @($alive); KilledPids = @($ids) }
}

function Get-ProcSnapshot {
    param([int]$ProcId)
    $p = $null
    try { $p = Get-Process -Id $ProcId -ErrorAction Stop } catch { return $null }
    $name = ''
    try { $name = [string]$p.ProcessName } catch { }
    $nameKey = $name.Trim().ToLowerInvariant()
    if ($nameKey.EndsWith('.exe')) { $nameKey = $nameKey.Substring(0, $nameKey.Length - 4) }
    $path = $null
    try { $path = [string]$p.Path } catch { $path = $null }
    $session = $null
    try { $session = [int]$p.SessionId } catch { $session = $null }
    $start = $null
    try { $start = $p.StartTime } catch { $start = $null }
    $title = ''
    try { $title = [string]$p.MainWindowTitle } catch { }
    return [pscustomobject]@{
        Id        = $ProcId
        Name      = $name
        NameKey   = $nameKey
        Path      = $path
        SessionId = $session
        StartTime = $start
        Title     = $title
    }
}

function Get-ProcessOwnerInfo {
    param([int]$ProcId)
    try {
        $cim = Get-CimInstance -ClassName Win32_Process -Filter ("ProcessId={0}" -f $ProcId) -ErrorAction Stop
        if ($null -eq $cim) { return $null }
        $owner = Invoke-CimMethod -InputObject $cim -MethodName GetOwner -ErrorAction Stop
        if ($null -eq $owner -or [int]$owner.ReturnValue -ne 0) { return $null }
        return [pscustomobject]@{ Domain = [string]$owner.Domain; User = [string]$owner.User }
    } catch { return $null }
}

function Get-ProtectReason {
    param($Snap, [hashtable]$OwnChain, [int]$CurrentSession)
    if ($OwnChain.ContainsKey($Snap.Id)) { return 'eigener-prozess' }
    if ($null -eq $Snap.SessionId) { return 'session-unbekannt' }
    if ([int]$Snap.SessionId -eq 0) { return 'session-0' }
    if ($CurrentSession -ge 0 -and [int]$Snap.SessionId -ne $CurrentSession) { return 'fremde-session' }
    if (Test-NameProtected -NameKey $Snap.NameKey) { return 'protect-list' }
    if ([string]::IsNullOrWhiteSpace($Snap.Path)) { return 'pfad-nicht-lesbar' }
    if (Test-UnderSystemPath -FullPath $Snap.Path) { return 'systempfad' }
    if (Test-PathProtectedByList -FullPath $Snap.Path) { return 'protect-list-pfad' }
    $owner = Get-ProcessOwnerInfo -ProcId $Snap.Id
    if ($null -eq $owner) { return 'besitzer-unbekannt' }
    $u = $owner.User.Trim()
    if ($u -match '^(?i)(SYSTEM|LOCAL SERVICE|NETWORK SERVICE|LOCAL SERVER|S-1-5-18|S-1-5-19|S-1-5-20)$') { return 'systemkonto' }
    return $null
}

function Test-StillActionable {
    param($Rec)
    $snap = Get-ProcSnapshot -ProcId $Rec.Pid
    if ($null -eq $snap) { return 'prozess-beendet' }
    if ($snap.NameKey -ne $Rec.NameKey) { return 'name-geaendert' }
    if ($null -ne $Rec.StartTime -and $null -ne $snap.StartTime) {
        if ($snap.StartTime -ne $Rec.StartTime) { return 'startzeit-geaendert' }
    }
    if (Test-NameProtected -NameKey $snap.NameKey) { return 'protect-list' }
    if ([string]::IsNullOrWhiteSpace($snap.Path)) { return 'pfad-nicht-lesbar' }
    if (Test-UnderSystemPath -FullPath $snap.Path) { return 'systempfad' }
    if (Test-PathProtectedByList -FullPath $snap.Path) { return 'protect-list-pfad' }
    return $null
}

# ============================================================================
# VRAM-Quellen
# ============================================================================
function Get-CounterProcessMemory {
    $data = @{}
    try {
        $samples = @((Get-Counter -Counter '\GPU Process Memory(*)\Dedicated Usage' -MaxSamples 1 -ErrorAction Stop).CounterSamples)
        foreach ($s in $samples) {
            $p = [string]$s.Path
            if ($p -match 'gpu process memory\(pid_(\d+)_') {
                $id = [int]$Matches[1]
                $val = [int64]$s.CookedValue
                if ($id -gt 0 -and $val -gt 0) {
                    if (-not $data.ContainsKey($id)) { $data[$id] = [int64]0 }
                    $data[$id] += $val
                }
            }
        }
        return @{ Ok = $true; Data = $data; Error = '' }
    } catch {
        return @{ Ok = $false; Data = @{}; Error = $_.Exception.Message }
    }
}

function Get-WddmProcessMemory {
    $wmiData = @{}
    $wmiOk = $false
    try {
        $rows = @(Get-CimInstance -ClassName Win32_PerfFormattedData_GPUPerformanceCounters_GPUProcessMemory -ErrorAction Stop)
        $wmiOk = $true
        foreach ($row in $rows) {
            $nm = [string]$row.Name
            if ($nm -match '^pid_(\d+)_') {
                $id = [int]$Matches[1]
                $val = [int64]$row.DedicatedUsage
                if ($id -gt 0 -and $val -gt 0) {
                    if (-not $wmiData.ContainsKey($id)) { $wmiData[$id] = [int64]0 }
                    $wmiData[$id] += $val
                }
            }
        }
    } catch {
        $wmiOk = $false
    }
    if ($wmiOk -and $wmiData.Count -gt 0) {
        return @{ Ok = $true; Data = $wmiData; Source = 'WDDM-WMI'; Error = '' }
    }
    $ctr = Get-CounterProcessMemory
    if ($ctr.Ok -and ($ctr.Data.Count -gt 0 -or -not $wmiOk)) {
        return @{ Ok = $true; Data = $ctr.Data; Source = 'WDDM-Counter'; Error = '' }
    }
    if ($wmiOk) {
        return @{ Ok = $true; Data = $wmiData; Source = 'WDDM-WMI'; Error = '' }
    }
    return @{ Ok = $false; Data = @{}; Source = 'nicht-verfuegbar'; Error = [string]$ctr.Error }
}

function Find-NvidiaSmi {
    try {
        $cmd = Get-Command 'nvidia-smi.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($null -ne $cmd -and -not [string]::IsNullOrWhiteSpace([string]$cmd.Source)) { return [string]$cmd.Source }
    } catch { }
    $candidates = @()
    if (-not [string]::IsNullOrWhiteSpace($env:SystemRoot)) {
        $candidates += (Join-Path $env:SystemRoot 'System32\nvidia-smi.exe')
    }
    if (-not [string]::IsNullOrWhiteSpace($env:ProgramFiles)) {
        $candidates += (Join-Path $env:ProgramFiles 'NVIDIA Corporation\NVSMI\nvidia-smi.exe')
    }
    foreach ($c in $candidates) {
        if (Test-Path -LiteralPath $c -PathType Leaf) { return $c }
    }
    return $null
}

function Invoke-ToolCapture {
    param([string]$FilePath, [string]$Arguments, [int]$TimeoutSec = 6)
    $proc = $null
    try {
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $FilePath
        $psi.Arguments = $Arguments
        $psi.UseShellExecute = $false
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $psi.CreateNoWindow = $true
        $proc = New-Object System.Diagnostics.Process
        $proc.StartInfo = $psi
        if (-not $proc.Start()) { return @{ Ok = $false; Output = ''; Error = 'Start fehlgeschlagen' } }
        $outTask = $proc.StandardOutput.ReadToEndAsync()
        $errTask = $proc.StandardError.ReadToEndAsync()
        if (-not $proc.WaitForExit($TimeoutSec * 1000)) {
            try { $proc.Kill() } catch { }
            try { [void]$proc.WaitForExit(1000) } catch { }
            return @{ Ok = $false; Output = ''; Error = 'Timeout' }
        }
        $out = ''
        try { $out = [string]$outTask.Result } catch { }
        return @{ Ok = ($proc.ExitCode -eq 0); Output = $out; Error = '' }
    } catch {
        return @{ Ok = $false; Output = ''; Error = $_.Exception.Message }
    } finally {
        if ($null -ne $proc) { try { $proc.Dispose() } catch { } }
    }
}

function Get-NvidiaSmiProcessMemory {
    $data = @{}
    $smi = Find-NvidiaSmi
    if ($null -eq $smi) {
        return @{ Available = $false; Ok = $false; Data = $data; Source = 'nicht-gefunden' }
    }
    $okAny = $false
    $queries = @(
        '--query-compute-apps=pid,process_name,used_memory --format=csv,noheader,nounits',
        '--query-graphics-apps=pid,process_name,used_memory --format=csv,noheader,nounits'
    )
    foreach ($q in $queries) {
        $res = Invoke-ToolCapture -FilePath $smi -Arguments $q -TimeoutSec 6
        if (-not $res.Ok) { continue }
        $okAny = $true
        foreach ($line in ($res.Output -split "`r?`n")) {
            $t = $line.Trim()
            if ($t.Length -eq 0) { continue }
            $parts = $t.Split(',')
            if ($parts.Length -lt 3) { continue }
            $pidText = $parts[0].Trim()
            $memText = $parts[$parts.Length - 1].Trim()
            $pidVal = 0
            $memVal = 0.0
            if (-not [int]::TryParse($pidText, [ref]$pidVal)) { continue }
            if (-not [double]::TryParse($memText, [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$memVal)) { continue }
            if ($pidVal -le 0 -or $memVal -lt 0) { continue }
            $bytes = [int64]($memVal * 1MB)
            if (-not $data.ContainsKey($pidVal)) { $data[$pidVal] = [int64]0 }
            if ($bytes -gt $data[$pidVal]) { $data[$pidVal] = $bytes }
        }
    }
    return @{ Available = $true; Ok = $okAny; Data = $data; Source = $smi }
}

# ============================================================================
# Hauptablauf
# ============================================================================
Write-Host '=== VRAM-CleanStar Lite-Mini (Protect-List / VRAM-Fokus) ===' -ForegroundColor Cyan
Write-Host ("Admin: {0} | PowerShell {1} | Session {2}" -f $(if ($isAdmin) { 'Ja' } else { 'Nein' }), $PSVersionTable.PSVersion, $mySession) -ForegroundColor DarkGray
Write-Host ("Protect-Regeln: eingebettet ({0} Namensregeln, {1} Pfadregeln)" -f $script:NameRules.Count, $script:PathRules.Count) -ForegroundColor DarkGray

$modeText = 'Schliessen (CloseMainWindow, danach Force)'
if ($DryRun) { $modeText = 'Dry-Run (es wird nichts beendet)' }
Write-Host ("Schwelle: {0} MB dedizierter VRAM | Graceful-Wartezeit: {1}s | Force: {2} | Modus: {3}" -f $MinMB, $GracefulWaitSec, $(if ($NoForce) { 'Nein (-NoForce)' } else { 'Ja (nach Graceful)' }), $modeText) -ForegroundColor DarkGray

[void](Write-LogRaw -Level 'INFO' -Message ("START admin={0} session={1} ps={2} dryRun={3} noForce={4} minMB={5} gracefulWaitSec={6} protectRules={7}(name)/{8}(path) log=`"{9}`"" -f $isAdmin, $mySession, $PSVersionTable.PSVersion, $DryRun, $NoForce, $MinMB, $GracefulWaitSec, $script:NameRules.Count, $script:PathRules.Count, $LogPath))

$wddm = Get-WddmProcessMemory
$nv = Get-NvidiaSmiProcessMemory

$vram = @{}
$sourceParts = @()
if ($wddm.Ok) {
    foreach ($k in $wddm.Data.Keys) { $vram[[int]$k] = [int64]$wddm.Data[$k] }
    $sourceParts += ("WDDM=OK ({0})" -f $wddm.Source)
} else {
    $sourceParts += 'WDDM=nicht-verfuegbar'
}
if ($nv.Ok) {
    foreach ($k in $nv.Data.Keys) {
        $kk = [int]$k
        $vb = [int64]$nv.Data[$k]
        if (-not $vram.ContainsKey($kk) -or $vb -gt $vram[$kk]) { $vram[$kk] = $vb }
    }
    $sourceParts += 'nvidia-smi=OK'
} elseif ($nv.Available) {
    $sourceParts += 'nvidia-smi=fehlgeschlagen'
} else {
    $sourceParts += 'nvidia-smi=nicht-gefunden'
}
$sourceText = $sourceParts -join ', '
Write-Host ("VRAM-Quellen: {0}" -f $sourceText) -ForegroundColor DarkGray
[void](Write-LogRaw -Level 'INFO' -Message ("VRAM-Quellen: {0}" -f $sourceText))

if (-not ($wddm.Ok -or $nv.Ok)) {
    Write-Host 'FEHLER: Keine VRAM-Datenquelle verfuegbar (WDDM GPU Process Memory und nvidia-smi fehlen oder sind fehlgeschlagen).' -ForegroundColor Red
    Write-Host 'Es wird nichts beendet (kein blindes Killen). Exitcode 2.' -ForegroundColor Red
    [void](Write-LogRaw -Level 'ERROR' -Message 'keine VRAM-Datenquelle - Abbruch ohne Aktion')
    exit 2
}

$ownChain = Get-OwnChainIds
$procTable = Get-ProcessTable

# VRAM pro App-Familie buendeln (alle PIDs gleicher EXE, Wurzel = oberster Vorfahre).
$familyByRoot = @{}
foreach ($procIdKey in @($vram.Keys | Sort-Object)) {
    $bytes = [int64]$vram[$procIdKey]
    if ($bytes -le 0) { continue }
    $procIdInt = [int]$procIdKey
    $singleMb = [math]::Round($bytes / 1MB, 1)
    if (-not $procTable.ContainsKey($procIdInt)) {
        Write-ProcLog -Level 'INFO' -ProcId $procIdInt -Name '?' -VramMB ([string]$singleMb) -Status 'nicht-mehr-vorhanden'
        continue
    }
    $fam = Get-AppFamilyInfo -Table $procTable -ProcId $procIdInt
    $rootId = [int]$fam.RootPid
    if (-not $familyByRoot.ContainsKey($rootId)) {
        $familyByRoot[$rootId] = @{ RootPid = $rootId; MemberPids = @($fam.MemberPids); VramBytes = [int64]0 }
    }
    $familyByRoot[$rootId].VramBytes += $bytes
}

$allRecords = New-Object System.Collections.ArrayList
foreach ($rootKey in @($familyByRoot.Keys | Sort-Object)) {
    $rootId = [int]$rootKey
    $family = $familyByRoot[$rootKey]
    $memberPids = @($family.MemberPids | Sort-Object)
    $memberText = 'family=' + ($memberPids -join ',')
    $mb = [math]::Round([double]$family.VramBytes / 1MB, 1)
    $snap = Get-ProcSnapshot -ProcId $rootId
    if ($null -eq $snap) {
        Write-ProcLog -Level 'INFO' -ProcId $rootId -Name '?' -VramMB ([string]$mb) -Status 'nicht-mehr-vorhanden' -Extra $memberText
        continue
    }
    $rec = [pscustomobject]@{
        Pid             = $rootId
        Name            = $snap.Name
        NameKey         = $snap.NameKey
        Path            = $snap.Path
        SessionId       = $snap.SessionId
        StartTime       = $snap.StartTime
        Title           = $snap.Title
        VramMB          = $mb
        MemberPids      = $memberPids
        MemberText      = $memberText
        Status          = ''
        Reason          = ''
        GracefulOutcome = ''
    }
    if ($mb -lt $MinMB) {
        $rec.Status = 'kein-vram-treffer'
        $rec.Reason = ("{0}MB<{1}MB" -f $mb, $MinMB)
        [void]$allRecords.Add($rec)
        Write-ProcLog -Level 'INFO' -ProcId $rec.Pid -Name $rec.NameKey -VramMB ([string]$mb) -Status 'kein-vram-treffer' -Reason $rec.Reason -Extra $memberText
        continue
    }
    $protectReason = Get-ProtectReason -Snap $snap -OwnChain $ownChain -CurrentSession $mySession
    if ($protectReason) {
        $rec.Status = 'geschuetzt'
        $rec.Reason = $protectReason
        [void]$allRecords.Add($rec)
        Write-ProcLog -Level 'INFO' -ProcId $rec.Pid -Name $rec.NameKey -VramMB ([string]$mb) -Status 'geschuetzt' -Reason $protectReason -Extra $memberText
    } else {
        $rec.Status = 'kandidat'
        [void]$allRecords.Add($rec)
        Write-ProcLog -Level 'INFO' -ProcId $rec.Pid -Name $rec.NameKey -VramMB ([string]$mb) -Status 'kandidat' -Extra $memberText
    }
}

$candidates = @($allRecords | Where-Object { $_.Status -eq 'kandidat' } | Sort-Object -Property VramMB -Descending)
$protectedList = @($allRecords | Where-Object { $_.Status -eq 'geschuetzt' } | Sort-Object -Property VramMB -Descending)
$belowList = @($allRecords | Where-Object { $_.Status -eq 'kein-vram-treffer' })

$sumMB = 0.0
foreach ($r in $candidates) { $sumMB += [double]$r.VramMB }
$sumMB = [math]::Round($sumMB, 1)

if ($protectedList.Count -gt 0) {
    Write-Host ("`n=== GESCHUETZTE PROZESSE (VRAM >= {0} MB) ===" -f $MinMB) -ForegroundColor DarkGray
    foreach ($r in $protectedList) {
        $win = ''
        if (-not [string]::IsNullOrWhiteSpace($r.Title)) { $win = " | $($r.Title)" }
        Write-Host ("  PID {0,-6} {1,-26} {2,8} MB  [{3}]{4}" -f $r.Pid, $r.NameKey, $r.VramMB, $r.Reason, $win) -ForegroundColor DarkGray
    }
}

Write-Host ("`n=== SCHLIESSBARE PROZESSE (VRAM >= {0} MB) ===" -f $MinMB) -ForegroundColor Cyan
if ($candidates.Count -eq 0) {
    Write-Host '  (keine)' -ForegroundColor Yellow
} else {
    foreach ($r in $candidates) {
        $win = ''
        if (-not [string]::IsNullOrWhiteSpace($r.Title)) { $win = " | $($r.Title)" }
        Write-Host ("  PID {0,-6} {1,-26} {2,8} MB{3}" -f $r.Pid, $r.NameKey, $r.VramMB, $win) -ForegroundColor White
    }
    Write-Host ("  Gesamt: {0} Prozess(e), ca. {1} MB dedizierter VRAM (Snapshot)" -f $candidates.Count, $sumMB) -ForegroundColor Green
}
if ($belowList.Count -gt 0) {
    Write-Host ("`nUnter Schwelle (< {0} MB): {1} Prozess(e) mit GPU-VRAM (kein Kandidat, nur im Log)" -f $MinMB, $belowList.Count) -ForegroundColor DarkGray
}

if ($candidates.Count -eq 0) {
    Write-Host "`nKeine schliessbaren Prozesse mit relevantem VRAM gefunden. Nichts zu tun." -ForegroundColor Yellow
    [void](Write-LogRaw -Level 'INFO' -Message 'ENDE keine Kandidaten')
    Write-Host ("Log: {0}" -f $LogPath) -ForegroundColor Gray
    exit 0
}

if ($DryRun) {
    Write-Host "`n=== DRY-RUN: Folgende Prozesse WUERDEN geschlossen ===" -ForegroundColor Yellow
    foreach ($r in $candidates) {
        Write-Host ("  [DRY-RUN] PID {0,-6} {1,-26} {2,8} MB" -f $r.Pid, $r.NameKey, $r.VramMB) -ForegroundColor Yellow
        Write-ProcLog -Level 'INFO' -ProcId $r.Pid -Name $r.NameKey -VramMB ([string]$r.VramMB) -Status 'dry-run' -Reason 'wuerde-geschlossen'
    }
    Write-Host ("Dry-Run beendet: {0} Kandidat(en), ca. {1} MB. Es wurde nichts beendet." -f $candidates.Count, $sumMB) -ForegroundColor Yellow
    [void](Write-LogRaw -Level 'INFO' -Message ("ENDE dry-run kandidaten={0} estimatedMB={1}" -f $candidates.Count, $sumMB))
    Write-Host ("Log: {0}" -f $LogPath) -ForegroundColor Gray
    exit 0
}

# --- Phase 1: CloseMainWindow (graceful) ---
$attempted = New-Object System.Collections.ArrayList
foreach ($r in $candidates) {
    $skip = Test-StillActionable -Rec $r
    if ($skip) {
        $r.Status = 'uebersprungen'
        $r.Reason = $skip
        Write-ProcLog -Level 'WARN' -ProcId $r.Pid -Name $r.NameKey -VramMB ([string]$r.VramMB) -Status 'uebersprungen' -Reason $skip
        Write-Host ("  [UEBERSPRUNGEN] PID {0} {1}: {2}" -f $r.Pid, $r.NameKey, $skip) -ForegroundColor Yellow
        continue
    }
    $outcome = 'fehler'
    try {
        $proc = Get-Process -Id $r.Pid -ErrorAction Stop
        $sent = $proc.CloseMainWindow()
        if ($sent) { $outcome = 'signal-gesendet' } else { $outcome = 'kein-hauptfenster' }
    } catch {
        $outcome = 'fehler: ' + (($_.Exception.Message -replace '\s+', ' ').Trim())
    }
    $r.GracefulOutcome = $outcome
    [void]$attempted.Add($r)
    Write-ProcLog -Level 'INFO' -ProcId $r.Pid -Name $r.NameKey -VramMB ([string]$r.VramMB) -Status 'graceful-anforderung' -Reason $outcome
    Write-Host ("  [GRACEFUL] PID {0} {1}: {2}" -f $r.Pid, $r.NameKey, $outcome) -ForegroundColor Gray
}

# Auf Beenden der Prozesse warten, denen ein CloseMainWindow-Signal gesendet wurde
$signals = @($attempted | Where-Object { $_.GracefulOutcome -eq 'signal-gesendet' })
if ($signals.Count -gt 0 -and $GracefulWaitSec -gt 0) {
    $deadline = (Get-Date).AddSeconds($GracefulWaitSec)
    while ($true) {
        $stillAlive = @($signals | Where-Object { $null -ne (Get-Process -Id $_.Pid -ErrorAction SilentlyContinue) })
        if ($stillAlive.Count -eq 0) { break }
        if ((Get-Date) -ge $deadline) { break }
        Start-Sleep -Milliseconds 300
    }
}

$remaining = New-Object System.Collections.ArrayList
foreach ($r in $attempted) {
    if ($null -eq (Get-Process -Id $r.Pid -ErrorAction SilentlyContinue)) {
        $r.Status = 'geschlossen'
        $r.Reason = 'graceful'
        Write-ProcLog -Level 'INFO' -ProcId $r.Pid -Name $r.NameKey -VramMB ([string]$r.VramMB) -Status 'geschlossen' -Reason 'graceful'
        Write-Host ("  [GESCHLOSSEN] PID {0} {1} (regulaer)" -f $r.Pid, $r.NameKey) -ForegroundColor Green
    } else {
        [void]$remaining.Add($r)
    }
}

# --- Phase 2: Force fuer verbleibende Prozesse (ausser -NoForce) ---
if ($remaining.Count -gt 0) {
    if ($NoForce) {
        Write-Host ("`n{0} Prozess(e) laufen noch, -NoForce aktiv -> kein Force." -f $remaining.Count) -ForegroundColor Yellow
    }

    foreach ($r in $remaining) {
        if ($NoForce) {
            $r.Status = 'nicht-geschlossen'
            $r.Reason = 'NoForce'
            Write-ProcLog -Level 'INFO' -ProcId $r.Pid -Name $r.NameKey -VramMB ([string]$r.VramMB) -Status 'nicht-geschlossen' -Reason 'NoForce'
            Write-Host ("  [OFFEN] PID {0} {1} (NoForce)" -f $r.Pid, $r.NameKey) -ForegroundColor Yellow
            continue
        }
        $skip = Test-StillActionable -Rec $r
        if ($skip) {
            $r.Status = 'uebersprungen'
            $r.Reason = $skip
            Write-ProcLog -Level 'WARN' -ProcId $r.Pid -Name $r.NameKey -VramMB ([string]$r.VramMB) -Status 'uebersprungen' -Reason $skip
            continue
        }
        $res = Stop-AppFamily -RootPid $r.Pid
        $alive = @($res.AlivePids)
        $errs = @($res.Errors)
        if ($alive.Count -gt 0 -or $errs.Count -gt 0) {
            $why = 'noch-aktiv-nach-force'
            if ($alive.Count -gt 0) { $why = 'noch-aktiv-nach-force: ' + ($alive -join ',') }
            if ($errs.Count -gt 0) { $why = 'fehler: ' + ($errs -join '; ') }
            $r.Status = 'fehler'
            $r.Reason = $why
            Write-ProcLog -Level 'ERROR' -ProcId $r.Pid -Name $r.NameKey -VramMB ([string]$r.VramMB) -Status 'fehler' -Reason $why -Extra $r.MemberText
            Write-Host ("  [FEHLER] PID {0} {1}: {2}" -f $r.Pid, $r.NameKey, $why) -ForegroundColor Red
        } else {
            $r.Status = 'erzwungen'
            $r.Reason = 'force-family'
            $killed = @($res.KilledPids)
            Write-ProcLog -Level 'INFO' -ProcId $r.Pid -Name $r.NameKey -VramMB ([string]$r.VramMB) -Status 'erzwungen' -Reason 'Stop-Process-Force-Family' -Extra ("killed=" + ($killed -join ','))
            Write-Host ("  [ERZWUNGEN] PID {0} {1} ({2} MB, {3} Prozess(e))" -f $r.Pid, $r.NameKey, $r.VramMB, $killed.Count) -ForegroundColor Green
        }
    }
}

# --- Zusammenfassung ---
$doneGraceful = @($candidates | Where-Object { $_.Status -eq 'geschlossen' })
$doneForced = @($candidates | Where-Object { $_.Status -eq 'erzwungen' })
$failedCount = @($candidates | Where-Object { $_.Status -eq 'fehler' }).Count
$openCount = @($candidates | Where-Object { $_.Status -eq 'nicht-geschlossen' -or $_.Status -eq 'uebersprungen' }).Count

$freedMB = 0.0
foreach ($r in @($doneGraceful + $doneForced)) { $freedMB += [double]$r.VramMB }
$freedMB = [math]::Round($freedMB, 1)

Write-Host "`n=== ERGEBNIS ===" -ForegroundColor Cyan
Write-Host ("  Regulaer geschlossen  : {0}" -f $doneGraceful.Count) -ForegroundColor Green
Write-Host ("  Erzwungen geschlossen : {0}" -f $doneForced.Count) -ForegroundColor Green
Write-Host ("  Offen / uebersprungen : {0}" -f $openCount) -ForegroundColor Yellow
$errColor = 'Gray'
if ($failedCount -gt 0) { $errColor = 'Red' }
Write-Host ("  Fehler                : {0}" -f $failedCount) -ForegroundColor $errColor
Write-Host ("  VRAM laut Snapshot    : ca. {0} MB freigegeben" -f $freedMB) -ForegroundColor Cyan
Write-Host ("  Log                   : {0}" -f $LogPath) -ForegroundColor Gray

[void](Write-LogRaw -Level 'INFO' -Message ("ENDE graceful={0} forced={1} open={2} errors={3} estimatedFreedMB={4}" -f $doneGraceful.Count, $doneForced.Count, $openCount, $failedCount, $freedMB))
exit 0
