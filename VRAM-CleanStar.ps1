#Requires -Version 5.1
<#
    VRAM-CleanStar - GPU- & VRAM-Optimizer (Extreme Edition)
    Hauptskript: interaktives Menue, CLI-Einstieg, geschuetzter Bereinigungsfluss.
    Kompatibel mit Windows PowerShell 5.1 und PowerShell 7.
    Aendert niemals Registry, Dienste oder Treiber. Beendet nur ausdruecklich
    freigegebene Benutzerprogramme nach Bestaetigung.
#>
[CmdletBinding()]
param(
    [string]$ConfigPath = '',
    [int]$MinMB = 0,
    [ValidateSet('Gaming', 'MaxVRAM', 'Safe', 'Custom')]
    [string]$Profile = '',
    [switch]$Analyze,
    [switch]$Cleanup
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

$script:AppTitle = 'VRAM-CleanStar - GPU & VRAM Optimizer (Extreme Edition)'
$script:ScriptRoot = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$script:ConfigState = $null
$script:Config = $null
$script:LogDir = ''
$script:MinMBOverride = 0
$script:IsAdmin = $false
$script:InputEof = $false
$script:ExitCode = 0

# -----------------------------------------------------------------------------
# Konsolen-/Eingabehelfer
# -----------------------------------------------------------------------------
function Write-MainSection {
    param([string]$Text)
    Write-Host ''
    Write-Host ("=== $Text ===") -ForegroundColor Cyan
}

function Write-MainInfo { param([string]$Text) Write-Host $Text }
function Write-MainOk { param([string]$Text) Write-Host $Text -ForegroundColor Green }
function Write-MainWarn { param([string]$Text) Write-Host $Text -ForegroundColor Yellow }
function Write-MainErr { param([string]$Text) Write-Host $Text -ForegroundColor Red }

function Limit-MainText {
    param([string]$Text, [int]$Max = 40)
    $t = if ($null -eq $Text) { '' } else { ([string]$Text).Trim() }
    $t = ($t -replace '[\r\n\t]+', ' ')
    if ($t.Length -le $Max) { return $t }
    $cut = $Max - 3
    if ($cut -lt 1) { $cut = 1 }
    return $t.Substring(0, $cut) + '...'
}

function Format-MainTime {
    param($Value)
    if ($null -eq $Value) { return '-' }
    try { return ([datetime]$Value).ToString('dd.MM.yyyy HH:mm:ss') } catch { return [string]$Value }
}

function Format-MainMB {
    param($Bytes, [int]$Decimals = 1)
    if ($null -eq $Bytes) { return 'n/a' }
    $v = [math]::Round([double]$Bytes / 1MB, $Decimals)
    return $v.ToString("N$Decimals", [Globalization.CultureInfo]::CurrentCulture)
}

function Get-MainField {
    param($Object, [string]$Key, $Default = $null)
    if ($null -eq $Object) { return $Default }
    if ($Object -is [System.Collections.IDictionary]) {
        if ($Object.Contains($Key)) { return $Object[$Key] }
        return $Default
    }
    $p = $Object.PSObject.Properties[$Key]
    if ($null -ne $p) { return $p.Value }
    return $Default
}

function Read-MainLine {
    param([string]$Prompt = '')
    if ($script:InputEof) { return $null }
    if ($Prompt) { Write-Host -NoNewline $Prompt }
    try { $line = [Console]::In.ReadLine() } catch { $line = $null }
    if ($null -eq $line) {
        $script:InputEof = $true
        Write-Host ''
        return $null
    }
    return $line
}

function Read-MainConfirm {
    param([string]$Prompt, [switch]$DefaultYes)
    $suffix = if ($DefaultYes) { ' [J/n]: ' } else { ' [j/N]: ' }
    $line = Read-MainLine -Prompt ($Prompt + $suffix)
    if ($null -eq $line) { return $false }
    $t = $line.Trim().ToLowerInvariant()
    if ($t -in @('j', 'ja', 'y', 'yes')) { return $true }
    if ($t -in @('n', 'nein', 'no')) { return $false }
    return [bool]$DefaultYes
}

function Wait-MainEnter {
    if ($script:InputEof) { return }
    Write-Host ''
    [void](Read-MainLine -Prompt 'Enter druecken, um fortzufahren... ')
}

function Test-MainAdmin {
    try {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        $pr = New-Object Security.Principal.WindowsPrincipal($id)
        return $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch { return $false }
}

function Save-MainConfig {
    try {
        [void](Save-CleanStarConfig -Config $script:Config -Path $script:ConfigPath)
        Write-CleanStarLog -LogDir $script:LogDir -Level INFO -Message "Konfiguration gespeichert: $($script:ConfigPath)"
        return $true
    } catch {
        Write-MainWarn ("Konfiguration konnte nicht gespeichert werden: " + $_.Exception.Message)
        Write-CleanStarLog -LogDir $script:LogDir -Level ERROR -Message ("Konfiguration speichern fehlgeschlagen: " + $_.Exception.Message)
        return $false
    }
}

function Get-MainSnapshot {
    param($AdaptersInfo = $null)
    try {
        if ($null -eq $AdaptersInfo) { $AdaptersInfo = Get-CleanStarAdapterInfo }
        return (Get-CleanStarSnapshot -Config $script:Config -AdaptersInfo $AdaptersInfo)
    } catch {
        Write-MainWarn ("GPU-Messung fehlgeschlagen: " + $_.Exception.Message)
        Write-CleanStarLog -LogDir $script:LogDir -Level ERROR -Message ("Snapshot fehlgeschlagen: " + $_.Exception.Message)
        return $null
    }
}

# -----------------------------------------------------------------------------
# Anzeigefunktionen
# -----------------------------------------------------------------------------
function Show-MainAdapters {
    param($Snapshot)
    if ($null -eq $Snapshot -or -not [bool]$Snapshot.Available) { Write-MainWarn '  Keine Adapterdaten verfügbar.'; return }
    $items = New-Object System.Collections.ArrayList
    foreach ($a in @($Snapshot.Adapters)) {
        $total = [int64](Get-MainField $a 'DedicatedTotalBytes' 0)
        $used = [int64](Get-MainField $a 'DedicatedUsedBytes' 0)
        $free = Get-MainField $a 'DedicatedFreeBytes' $null
        $sharedUsed = [int64](Get-MainField $a 'SharedUsedBytes' 0)
        $util = [double](Get-MainField $a 'EngineUtilPct' 0)
        $idx = [int](Get-MainField $a 'Index' -1)
        $isSoft = [bool](Get-MainField $a 'IsSoftware' $false)
        [void]$items.Add([PSCustomObject]@{
            Nr             = if ($idx -ge 0) { [string]$idx } else { '-' }
            Adapter        = Limit-MainText ([string](Get-MainField $a 'Name' 'Unbekannt')) 34
            Hersteller     = [string](Get-MainField $a 'Vendor' 'Unbekannt')
            Typ            = if ($isSoft) { 'Software' } else { 'Hardware' }
            'VRAM ges. MB' = if ($total -gt 0) { [math]::Round($total / 1MB, 0) } else { '-' }
            'Belegt MB'    = [math]::Round($used / 1MB, 0)
            'Frei MB'      = if ($null -ne $free) { [math]::Round([double]$free / 1MB, 0) } else { '-' }
            'Shared belegt MB' = [math]::Round($sharedUsed / 1MB, 0)
            'GPU %'        = [math]::Round($util, 1)
            LUID           = [string](Get-MainField $a 'LuidKey' '')
        })
    }
    if ($items.Count -eq 0) { Write-MainWarn '  Keine Adapter gefunden.'; return }
    Write-Host (($items | Format-Table -AutoSize | Out-String -Width 240).TrimEnd())
}

function Show-MainTotals {
    param($Snapshot)
    if ($null -eq $Snapshot -or -not [bool]$Snapshot.Available) { Write-MainWarn '  Keine GPU-Messdaten verfügbar.'; return }
    $t = Get-MainField $Snapshot 'Totals' $null
    if ($null -eq $t) { Write-MainWarn '  Keine Summendaten verfügbar.'; return }
    $total = [int64](Get-MainField $t 'TotalDedicatedBytes' 0)
    $used = [int64](Get-MainField $t 'TotalDedicatedUsedBytes' 0)
    $free = [int64](Get-MainField $t 'TotalDedicatedFreeBytes' 0)
    $sharedUsed = [int64](Get-MainField $t 'TotalSharedUsedBytes' 0)
    $sharedLimit = [int64](Get-MainField $t 'TotalSharedLimitBytes' 0)
    $util = [double](Get-MainField $t 'EngineUtilPct' 0)
    $procDed = [int64](Get-MainField $t 'ProcessDedicatedSumBytes' 0)
    $overhead = [int64](Get-MainField $t 'ReservedOverheadBytes' 0)
    $src = [string](Get-MainField $Snapshot 'Source' 'Unbekannt')
    $engOk = [bool](Get-MainField $Snapshot 'EngineDataAvailable' $false)
    Write-Host ("  Datenquelle: {0} | Zeit: {1} | Engine-Daten: {2}" -f $src, (Format-MainTime (Get-MainField $Snapshot 'Timestamp' $null)), $(if ($engOk) { 'ja' } else { 'nein' }))
    if ($total -gt 0) {
        $pct = [math]::Round(($used / [double]$total) * 100.0, 1)
        Write-Host ("  Dedizierter VRAM: gesamt {0} MB | belegt {1} MB ({2} %) | frei {3} MB" -f (Format-MainMB $total 0), (Format-MainMB $used 0), $pct.ToString('0.0'), (Format-MainMB $free 0))
    } else {
        Write-Host ("  Dedizierter VRAM: gesamt unbekannt | belegt {0} MB | frei unbekannt" -f (Format-MainMB $used 0))
    }
    Write-Host ("  Shared-Speicher: belegt {0} MB | Limit ca. {1} MB" -f (Format-MainMB $sharedUsed 0), (Format-MainMB $sharedLimit 0))
    Write-Host ("  GPU-Auslastung gesamt: {0} % | Prozesssumme dediziert: {1} MB | Reserviert/Treiber-Overhead: {2} MB" -f $util.ToString('0.0'), (Format-MainMB $procDed 0), (Format-MainMB $overhead 0))
    $errs = @(Get-MainField $Snapshot 'Errors' @())
    if ($errs.Count -gt 0) {
        foreach ($er in $errs) { Write-MainWarn ("  Hinweis zur Datenquelle: " + [string]$er) }
    }
}

function Show-MainProcessRows {
    param($Rows, [int]$StartRank = 1)
    $items = New-Object System.Collections.ArrayList
    $rank = $StartRank
    foreach ($r in @($Rows)) {
        $win = '-'
        if ([bool]$r.HasWindow -and [bool]$script:Config.Settings.ShowWindowTitles) { $win = Limit-MainText ([string]$r.WindowTitle) 30 }
        [void]$items.Add([PSCustomObject]@{
            '#'        = $rank
            PID        = [int]$r.PID
            Prozess    = Limit-MainText ([string]$r.DisplayName) 26
            Kategorie  = Get-CleanStarCategoryLabel ([string]$r.Category)
            'Ded. MB'  = [math]::Round([double]$r.DedicatedBytes / 1MB, 1)
            'Shared MB'= [math]::Round([double]$r.SharedBytes / 1MB, 1)
            'Gesamt MB'= [math]::Round([double]$r.TotalBytes / 1MB, 1)
            'GPU %'    = [math]::Round([double]$r.EngineUtilPct, 1)
            Status     = Limit-MainText ([string]$r.StatusLabel) 24
            Fenster    = $win
        })
        $rank++
    }
    if ($items.Count -eq 0) { Write-MainInfo '  (keine Prozesse)'; return }
    Write-Host (($items | Format-Table -AutoSize | Out-String -Width 240).TrimEnd())
}

function Show-MainGroups {
    param($Groups)
    $items = New-Object System.Collections.ArrayList
    $i = 1
    foreach ($g in @($Groups)) {
        [void]$items.Add([PSCustomObject]@{
            Nr            = $i
            Anwendung     = Limit-MainText ([string]$g.DisplayName) 26
            Kategorie     = Get-CleanStarCategoryLabel ([string]$g.Category)
            Prozesse      = [int]$g.ProcessCount
            Fenster       = [int]$g.WindowCount
            'Ded. MB'     = [math]::Round([double]$g.DedicatedBytes / 1MB, 1)
            'Shared MB'   = [math]::Round([double]$g.SharedBytes / 1MB, 1)
            'Gesamt MB'   = [math]::Round([double]$g.TotalBytes / 1MB, 1)
            'GPU %'       = [math]::Round([double]$g.EngineUtilPct, 1)
            Risiko        = [string]$g.Risk
            Hinweis       = Limit-MainText ([string]$g.Note) 46
        })
        $i++
    }
    if ($items.Count -eq 0) { Write-MainInfo '  (keine Kandidaten)'; return }
    Write-Host (($items | Format-Table -AutoSize | Out-String -Width 250).TrimEnd())
}

function Show-MainComparison {
    param($Comparison)
    if ($null -eq $Comparison) { Write-MainWarn '  Kein Vergleich vorhanden.'; return }
    $before = Get-MainField $Comparison 'Before' $null
    $after = Get-MainField $Comparison 'After' $null
    $prof = [string](Get-MainField $Comparison 'ProfileName' '')
    Write-Host ("  Profil: {0} | Zeitpunkt: {1}" -f $(if ($prof) { $prof } else { '-' }), (Format-MainTime (Get-MainField $Comparison 'Timestamp' $null)))
    if ($null -ne $before) {
        Write-Host ("  Vorher : dediziert belegt {0} MB von {1} MB | frei {2} MB | Shared belegt {3} MB | GPU {4} %" -f `
            (Format-MainMB (Get-MainField $before 'DedicatedUsedBytes' 0) 0), (Format-MainMB (Get-MainField $before 'DedicatedTotalBytes' 0) 0), `
            (Format-MainMB (Get-MainField $before 'DedicatedFreeBytes' 0) 0), (Format-MainMB (Get-MainField $before 'SharedUsedBytes' 0) 0), `
            ([double](Get-MainField $before 'EngineUtilPct' 0)).ToString('0.0'))
    }
    if ($null -ne $after) {
        Write-Host ("  Nachher: dediziert belegt {0} MB von {1} MB | frei {2} MB | Shared belegt {3} MB | GPU {4} %" -f `
            (Format-MainMB (Get-MainField $after 'DedicatedUsedBytes' 0) 0), (Format-MainMB (Get-MainField $after 'DedicatedTotalBytes' 0) 0), `
            (Format-MainMB (Get-MainField $after 'DedicatedFreeBytes' 0) 0), (Format-MainMB (Get-MainField $after 'SharedUsedBytes' 0) 0), `
            ([double](Get-MainField $after 'EngineUtilPct' 0)).ToString('0.0'))
    } else {
        Write-MainWarn '  Nachher: keine Messung verfügbar (Vergleich nur mit Schätzung).'
    }

    $freedDed = Get-MainField $Comparison 'MeasuredFreedDedicatedBytes' $null
    $freedShared = Get-MainField $Comparison 'MeasuredFreedSharedBytes' $null
    $pct = Get-MainField $Comparison 'PercentOfUsedDedicatedFreed' $null
    if ($null -ne $freedDed) {
        $v = [double]$freedDed
        if ($v -gt 0) {
            Write-MainOk ("  Gemessene Freigabe dediziert: {0} MB ({1} % der vorher belegten dedizierten VRAM)" -f (Format-MainMB $v 1), $(if ($null -ne $pct) { ([double]$pct).ToString('0.0') } else { 'n/a' }))
        } elseif ($v -lt 0) {
            Write-MainWarn ("  Gemessene Veränderung dediziert: +{0} MB zusaetzlich belegt (keine Freigabe messbar)" -f (Format-MainMB ([math]::Abs($v)) 1))
        } else {
            Write-MainInfo '  Gemessene Veränderung dediziert: 0 MB (keine messbare Freigabe)'
        }
    }
    if ($null -ne $freedShared) {
        $vs = [double]$freedShared
        if ($vs -gt 0) { Write-MainInfo ("  Gemessene Freigabe Shared: {0} MB" -f (Format-MainMB $vs 1)) }
        elseif ($vs -lt 0) { Write-MainInfo ("  Gemessene Veränderung Shared: +{0} MB zusaetzlich belegt" -f (Format-MainMB ([math]::Abs($vs)) 1)) }
        else { Write-MainInfo '  Gemessene Veränderung Shared: 0 MB' }
    }
    $du = Get-MainField $Comparison 'DeltaEngineUtilPct' $null
    if ($null -ne $du) {
        $u = [double]$du
        $uText = if ($u -gt 0) { '+' + $u.ToString('0.0') } else { $u.ToString('0.0') }
        Write-MainInfo ("  GPU-Auslastung: Veränderung {0} Prozentpunkte" -f $uText)
    }

    Write-Host ("  Ausgewählt: {0} Prozess(e) | Geschlossen: {1} (davon erzwungen: {2})" -f (Get-MainField $Comparison 'SelectedCount' 0), (Get-MainField $Comparison 'ClosedCount' 0), (Get-MainField $Comparison 'ForceClosedCount' 0))
    Write-Host ("  Geschätzte Freigabe durch geschlossene Prozesse: dediziert {0} MB | Shared {1} MB | gesamt {2} MB" -f `
        (Format-MainMB (Get-MainField $Comparison 'EstimatedFreedDedicatedBytes' 0) 1), `
        (Format-MainMB (Get-MainField $Comparison 'EstimatedFreedSharedBytes' 0) 1), `
        (Format-MainMB (Get-MainField $Comparison 'EstimatedFreedTotalBytes' 0) 1))

    $closed = @(Get-MainField $Comparison 'ClosedEntries' @())
    if ($closed.Count -gt 0) {
        $ci = New-Object System.Collections.ArrayList
        foreach ($c in $closed) {
            [void]$ci.Add([PSCustomObject]@{
                Anwendung   = Limit-MainText ([string](Get-MainField $c 'DisplayName' (Get-MainField $c 'Name' ''))) 24
                PID         = Get-MainField $c 'PID' ''
                'Ded. MB'   = [math]::Round([double](Get-MainField $c 'DedicatedBytes' 0) / 1MB, 1)
                'Shared MB' = [math]::Round([double](Get-MainField $c 'SharedBytes' 0) / 1MB, 1)
                Methode     = [string](Get-MainField $c 'Method' '')
            })
        }
        Write-Host ''
        Write-Host '  Geschlossene Prozesse:'
        Write-Host (($ci | Format-Table -AutoSize | Out-String -Width 200).TrimEnd())
    }

    $adps = @(Get-MainField $Comparison 'AdapterComparison' @())
    $adpItems = New-Object System.Collections.ArrayList
    foreach ($a in $adps) {
        if ([bool](Get-MainField $a 'IsSoftware' $false)) { continue }
        $afterUsed = Get-MainField $a 'AfterUsedBytes' $null
        $delta = Get-MainField $a 'DeltaBytes' $null
        $deltaText = '-'
        if ($null -ne $delta) {
            $dmb = [math]::Round([double]$delta / 1MB, 1)
            $deltaText = if ($dmb -gt 0) { '+' + $dmb.ToString('0.0') } elseif ($dmb -lt 0) { $dmb.ToString('0.0') } else { '0,0' }
        }
        [void]$adpItems.Add([PSCustomObject]@{
            Adapter          = Limit-MainText ([string](Get-MainField $a 'Name' 'Unbekannt')) 30
            'Vorher belegt MB' = [math]::Round([double](Get-MainField $a 'BeforeUsedBytes' 0) / 1MB, 1)
            'Nachher belegt MB' = if ($null -ne $afterUsed) { [math]::Round([double]$afterUsed / 1MB, 1) } else { '-' }
            'Delta MB (negativ = frei)' = $deltaText
            'Frei vorher MB' = if ($null -ne (Get-MainField $a 'BeforeFreeBytes' $null)) { [math]::Round([double](Get-MainField $a 'BeforeFreeBytes' 0) / 1MB, 1) } else { '-' }
            'Frei nachher MB' = if ($null -ne (Get-MainField $a 'AfterFreeBytes' $null)) { [math]::Round([double](Get-MainField $a 'AfterFreeBytes' 0) / 1MB, 1) } else { '-' }
        })
    }
    if ($adpItems.Count -gt 0) {
        Write-Host '  Je Grafikadapter:'
        Write-Host (($adpItems | Format-Table -AutoSize | Out-String -Width 220).TrimEnd())
    }
    $note = [string](Get-MainField $Comparison 'Note' '')
    if ($note) { Write-MainInfo ("  Hinweis: " + $note) }
}

function Copy-MainEntry {
    param($Entry, [string]$Method)
    return @{
        DisplayName    = [string]$Entry.DisplayName
        Name           = [string]$Entry.Name
        NameKey        = [string]$Entry.NameKey
        PID            = [int]$Entry.PID
        DedicatedBytes = [int64]$Entry.DedicatedBytes
        SharedBytes    = [int64]$Entry.SharedBytes
        TotalBytes     = [int64]$Entry.TotalBytes
        Method         = $Method
    }
}

# -----------------------------------------------------------------------------
# Bereinigungsfluss (Auswahl -> Bestaetigung -> regulaer -> optional erzwungen)
# -----------------------------------------------------------------------------
function Format-MainEntryList {
    param($Entries, [int]$Max = 8)
    $list = @($Entries)
    $names = @($list | ForEach-Object { "{0} (PID {1})" -f $_.DisplayName, $_.PID })
    if ($names.Count -le $Max) { return ($names -join ', ') }
    return (($names[0..($Max - 1)] -join ', ') + (" ... (+{0} weitere)" -f ($names.Count - $Max)))
}

function ConvertTo-MainGroupsFromRows {
    param($Rows, [string]$Category = '')
    $groups = @{}
    foreach ($r in @($Rows)) {
        if (-not [bool]$r.Eligible) { continue }
        if ($Category -and [string]$r.Category -ne $Category) { continue }
        $k = [string]$r.NameKey
        if (-not $groups.ContainsKey($k)) {
            $groups[$k] = @{
                NameKey = $k; Name = [string]$r.Name; DisplayName = [string]$r.DisplayName; Category = [string]$r.Category;
                Risk = [string]$r.Risk; SafeProfile = [bool]$r.SafeProfile; Note = [string]$r.Note;
                DedicatedBytes = [int64]0; SharedBytes = [int64]0; TotalBytes = [int64]0; EngineUtilPct = [double]0;
                ProcessCount = 0; WindowCount = 0; Processes = @()
            }
        }
        $g = $groups[$k]
        $g.DedicatedBytes += [int64]$r.DedicatedBytes
        $g.SharedBytes += [int64]$r.SharedBytes
        $g.TotalBytes += [int64]$r.TotalBytes
        if ([double]$r.EngineUtilPct -gt [double]$g.EngineUtilPct) { $g.EngineUtilPct = [double]$r.EngineUtilPct }
        $g.ProcessCount += 1
        if ([bool]$r.HasWindow) { $g.WindowCount += 1 }
        $g.Processes += @{
            PID = [int]$r.PID; StartTime = $r.StartTime; HasWindow = [bool]$r.HasWindow; WindowTitle = [string]$r.WindowTitle;
            DedicatedBytes = [int64]$r.DedicatedBytes; SharedBytes = [int64]$r.SharedBytes; TotalBytes = [int64]$r.TotalBytes;
            SessionId = [int]$r.SessionId; Name = [string]$r.Name; NameKey = [string]$r.NameKey; DisplayName = [string]$r.DisplayName
        }
    }
    $out = @($groups.Values | Sort-Object -Property @{ Expression = { $_.TotalBytes }; Descending = $true }, @{ Expression = { $_.NameKey }; Ascending = $true })
    foreach ($g in $out) {
        $g.DedicatedMB = [math]::Round([double]$g.DedicatedBytes / 1MB, 1)
        $g.SharedMB = [math]::Round([double]$g.SharedBytes / 1MB, 1)
        $g.TotalMB = [math]::Round([double]$g.TotalBytes / 1MB, 1)
    }
    return $out
}

function Invoke-MainGroupCleanup {
    param([string]$ProfileLabel, [string]$ActionMode, $Groups, $Before, $Rows, [switch]$BrowserFlow)
    $list = @($Groups)
    if ($list.Count -eq 0) { Write-MainInfo 'Keine Kandidaten vorhanden.'; return }
    Write-MainInfo 'Kandidaten (nichts wird ohne deine Auswahl und Bestaetigung geschlossen):'
    Show-MainGroups -Groups $list
    if ($BrowserFlow) { Write-MainInfo 'Hinweis: Tabs werden niemals einzeln beendet. Geschlossen wird nur das gesamte Browserprogramm nach Bestaetigung.' }
    if ($ActionMode -eq 'Analyze') { Write-MainInfo 'Profil ist auf "Nur analysieren" gesetzt. Es wird nichts geschlossen.'; return }
    if ($ActionMode -eq 'Suggest') {
        Write-MainInfo 'Profil ist auf "Vorschlagen" gesetzt. Es wird nichts automatisch geschlossen.'
        if ($script:InputEof) { return }
        if (-not (Read-MainConfirm -Prompt 'Trotzdem interaktiv auswaehlen und schliessen?')) { return }
    }
    $selection = $null
    while ($true) {
        $line = Read-MainLine -Prompt 'Auswahl (z. B. 1,3 oder 2-4 oder "a" fuer alle, 0 = Abbruch): '
        if ($null -eq $line) { return }
        $selection = Resolve-CleanStarSelection -InputText $line -Count $list.Count
        if ($selection.Cancelled) { Write-MainInfo 'Abgebrochen.'; return }
        if ($selection.Valid) { break }
        Write-MainWarn ("Ungueltige Auswahl: " + [string]$selection.Error)
    }
    $selectedGroups = New-Object System.Collections.ArrayList
    foreach ($i in @($selection.Indices)) { [void]$selectedGroups.Add($list[$i - 1]) }
    $entries = New-Object System.Collections.ArrayList
    $apps = 0; $procCount = 0; $dedSum = [int64]0; $shrSum = [int64]0
    $summaryLines = New-Object System.Collections.ArrayList
    foreach ($g in $selectedGroups) {
        $apps += 1
        [void]$summaryLines.Add(("  - {0}: {1} Prozess(e), {2} MB dediziert + {3} MB Shared" -f $g.DisplayName, $g.ProcessCount, (Format-MainMB $g.DedicatedBytes 1), (Format-MainMB $g.SharedBytes 1)))
        foreach ($p in @($g.Processes)) {
            [void]$entries.Add(@{
                DisplayName = [string]$g.DisplayName; Name = [string]$p.Name; NameKey = [string]$p.NameKey; PID = [int]$p.PID;
                StartTime = $p.StartTime; SessionId = [int]$p.SessionId; HasWindow = [bool]$p.HasWindow;
                DedicatedBytes = [int64]$p.DedicatedBytes; SharedBytes = [int64]$p.SharedBytes; TotalBytes = [int64]$p.TotalBytes;
                Category = [string]$g.Category
            })
            $procCount += 1; $dedSum += [int64]$p.DedicatedBytes; $shrSum += [int64]$p.SharedBytes
        }
    }
    Write-MainSection 'Auswahl bestaetigen'
    foreach ($l in $summaryLines) { Write-MainInfo $l }
    $q = "Ausgewaehlte {0} App(s) ({1} Prozess(e), geschaetzt {2} MB dediziert + {3} MB Shared) regulaer schliessen?" -f $apps, $procCount, (Format-MainMB $dedSum 1), (Format-MainMB $shrSum 1)
    if ($script:InputEof) { return }
    if (-not (Read-MainConfirm -Prompt $q)) { Write-MainInfo 'Abgebrochen - nichts wurde geschlossen.'; return }
    Write-CleanStarLog -LogDir $script:LogDir -Level ACTION -Message ("Bereinigung gestartet: Profil={0}; Apps={1}; Prozesse={2}" -f $ProfileLabel, $apps, $procCount)
    Write-MainInfo ("Regulaeres Schliessen wird angefordert (Wartezeit bis {0} s)..." -f $script:Config.Settings.GracefulTimeoutSec)
    $graceful = Invoke-CleanStarGracefulClose -Entries @($entries.ToArray()) -Config $script:Config -LogDir $script:LogDir
    $closed = New-Object System.Collections.ArrayList
    foreach ($e in @($graceful.Exited)) { [void]$closed.Add((Copy-MainEntry -Entry $e -Method 'Regulaer')) }
    if (@($graceful.Exited).Count -gt 0) { Write-MainOk ("Regulaer geschlossen ({0}): {1}" -f @($graceful.Exited).Count, (Format-MainEntryList -Entries @($graceful.Exited))) }
    if (@($graceful.NoWindow).Count -gt 0) { Write-MainInfo ("Ohne Hauptfenster / kein regulaeres Schliessen moeglich ({0}): {1}" -f @($graceful.NoWindow).Count, (Format-MainEntryList -Entries @($graceful.NoWindow))) }
    if (@($graceful.Skipped).Count -gt 0) {
        Write-MainWarn ("Uebersprungen ({0}):" -f @($graceful.Skipped).Count)
        foreach ($s in @($graceful.Skipped)) { Write-MainWarn ("  - {0} (PID {1}): {2}" -f $s.Entry.DisplayName, $s.Entry.PID, $s.Reason) }
    }
    $remaining = @($graceful.Remaining)
    if ($remaining.Count -gt 0) { Write-MainWarn ("Noch aktiv nach regulaerem Schliessen ({0}): {1}" -f $remaining.Count, (Format-MainEntryList -Entries $remaining)) }

    if ($remaining.Count -gt 0 -and [bool]$script:Config.Settings.AllowForceAfterConfirm -and -not $script:InputEof) {
        Write-MainWarn ("Achtung: {0} Prozess(e) laufen noch. Erzwungenes Beenden kann ungespeicherte Daten verwerfen." -f $remaining.Count)
        if (Read-MainConfirm -Prompt ("Verbleibende {0} Prozess(e) erzwungen beenden?" -f $remaining.Count)) {
            $doForce = $true
            if ([bool]$script:Config.Settings.RequireDoubleConfirmForForce) {
                Write-MainWarn 'Letzte Warnung: Ungespeicherte Daten gehen unwiderruflich verloren. Schutzregeln, PID, Name und Startzeit werden vor jedem Beenden erneut geprueft.'
                $doForce = Read-MainConfirm -Prompt 'Wirklich erzwungen beenden?'
            }
            if ($doForce) {
                $fr = Invoke-CleanStarForceClose -Entries $remaining -Config $script:Config -LogDir $script:LogDir
                foreach ($e in @($fr.Closed)) { [void]$closed.Add((Copy-MainEntry -Entry $e -Method 'Erzwungen')) }
                if (@($fr.Closed).Count -gt 0) { Write-MainOk ("Erzwungen beendet ({0}): {1}" -f @($fr.Closed).Count, (Format-MainEntryList -Entries @($fr.Closed))) }
                foreach ($f in @($fr.Failed)) { Write-MainErr ("Fehler beim Erzwingen: {0} (PID {1}): {2}" -f $f.Entry.DisplayName, $f.Entry.PID, $f.Error) }
                foreach ($s in @($fr.Skipped)) { Write-MainWarn ("Uebersprungen: {0} (PID {1}): {2}" -f $s.Entry.DisplayName, $s.Entry.PID, $s.Reason) }
            } else { Write-MainInfo 'Erzwungenes Beenden abgelehnt.' }
        } else { Write-MainInfo 'Erzwungenes Beenden abgelehnt.' }
    }

    $settle = [int]$script:Config.Settings.MeasurementSettleMs
    if ($settle -lt 0) { $settle = 0 }
    if ($settle -gt 10000) { $settle = 10000 }
    if ($settle -gt 0) { Start-Sleep -Milliseconds $settle }
    Write-MainInfo 'Nachher-Messung wird erstellt...'
    $after = Get-MainSnapshot
    $forceCount = @($closed | Where-Object { $_.Method -eq 'Erzwungen' }).Count
    $comparison = Get-CleanStarCleanupComparison -Before $Before -After $after -ClosedEntries @($closed.ToArray()) -SelectedEntries @($entries.ToArray()) -ProfileName $ProfileLabel -ForceClosedCount $forceCount
    $savedPath = Save-CleanStarComparison -Comparison $comparison -LogDir $script:LogDir
    Write-MainSection 'Vorher/Nachher-Vergleich'
    Show-MainComparison -Comparison $comparison
    if ($savedPath) { Write-MainInfo ("Vergleich gespeichert: " + $savedPath) }
    Write-CleanStarLog -LogDir $script:LogDir -Level INFO -Message ("Bereinigung abgeschlossen: Profil={0}; ausgewaehlt={1}; geschlossen={2}; erzwungen={3}; gemessene Freigabe dediziert={4} MB; Shared={5} MB" -f $ProfileLabel, $procCount, $closed.Count, $forceCount, (Format-MainMB (Get-MainField $comparison 'MeasuredFreedDedicatedBytes' 0) 1), (Format-MainMB (Get-MainField $comparison 'MeasuredFreedSharedBytes' 0) 1))
}

function Get-MainRunningGames {
    param($Rows)
    return @($Rows | Where-Object { [bool]$_.IsGame } | Sort-Object -Property @{ Expression = { $_.TotalBytes }; Descending = $true })
}

function Invoke-MainCleanupFlow {
    param([string]$ProfileName)
    if (-not $script:Config.Profiles.ContainsKey($ProfileName)) { Write-MainErr ("Unbekanntes Profil: " + $ProfileName); return }
    $profileDef = $script:Config.Profiles[$ProfileName]
    Write-MainSection ("Bereinigung - Profil " + $ProfileName)
    Write-MainInfo ("Beschreibung: " + $profileDef.Description)
    if ($ProfileName -eq 'Gaming') { Write-MainInfo 'Gaming-Modus: Laufende Spiele werden automatisch erkannt und niemals beendet. Launcher gelten nur bei laufendem Spiel als Kandidat.' }
    $adapters = Get-CleanStarAdapterInfo
    $before = Get-MainSnapshot -AdaptersInfo $adapters
    if ($null -eq $before -or -not [bool]$before.Available) { Write-MainWarn 'GPU-Messdaten nicht verfuegbar - Bereinigung ohne Messung nicht moeglich.'; return }
    Show-MainTotals -Snapshot $before
    $rows = @(Get-CleanStarProcessAnalysis -Config $script:Config -Snapshot $before -AdaptersInfo $adapters)
    $games = @(Get-MainRunningGames -Rows $rows)
    if ($games.Count -gt 0) { Write-MainInfo ("Laufende Spiele erkannt und geschuetzt: " + (($games | ForEach-Object { $_.DisplayName }) -join ', ')) }
    $groupResult = Get-CleanStarProcessGroups -Rows $rows -Config $script:Config -ProfileName $ProfileName -RunningGames $games -MinMBOverride $script:MinMBOverride
    Write-MainInfo ("Schwelle: {0} MB gesamt pro Anwendung | {1} freigegebene App(s) insgesamt | {2} unterhalb der Schwelle" -f $groupResult.ThresholdMB, $groupResult.EligibleCount, $groupResult.BelowThresholdCount)
    if (@($groupResult.ExcludedLaunchers).Count -gt 0) {
        $names = @($groupResult.ExcludedLaunchers | ForEach-Object { $_.DisplayName } | Select-Object -Unique)
        Write-MainInfo ("Launcher zurueckgestellt (kein laufendes Spiel erkannt): " + ($names -join ', '))
    }
    Invoke-MainGroupCleanup -ProfileLabel $ProfileName -ActionMode ([string]$groupResult.ActionMode) -Groups @($groupResult.Candidates) -Before $before -Rows $rows
}

# -----------------------------------------------------------------------------
# Menuefunktionen
# -----------------------------------------------------------------------------
function Invoke-MainFullAnalysis {
    Write-MainSection 'Vollstaendige GPU- und VRAM-Analyse'
    $adapters = Get-CleanStarAdapterInfo
    $snap = Get-MainSnapshot -AdaptersInfo $adapters
    if ($null -eq $snap -or -not [bool]$snap.Available) {
        Write-MainWarn 'Keine GPU-Messdaten verfuegbar (WMI/Performance-Counter nicht lesbar).'
        if ($null -ne $adapters) {
            Write-MainInfo ("Adapterquelle: {0}" -f [string](Get-MainField $adapters 'Source' '?'))
            foreach ($a in @(Get-MainField $adapters 'Adapters' @())) { Write-MainInfo ("  - {0} ({1})" -f [string]$a.Name, [string]$a.Vendor) }
        }
        return $false
    }
    $interopText = if ([bool](Get-MainField $adapters 'InteropAvailable' $false)) { 'ja' } else { 'nein' }
    Write-MainInfo ("Adapterquelle: {0} | DXGI-Interop: {1} | Datenquelle: {2}" -f [string](Get-MainField $adapters 'Source' '?'), $interopText, [string]$snap.Source)
    Show-MainAdapters -Snapshot $snap
    Show-MainTotals -Snapshot $snap
    $rows = @(Get-CleanStarProcessAnalysis -Config $script:Config -Snapshot $snap -AdaptersInfo $adapters)
    $minMB = [int]$script:Config.Settings.MinReportMB
    $shown = @($rows | Where-Object { [double]$_.TotalMB -ge $minMB })
    Write-MainSection ("Prozesse mit mindestens {0} MB GPU-Speicher ({1} von {2})" -f $minMB, $shown.Count, $rows.Count)
    Show-MainProcessRows -Rows $shown
    $games = @(Get-MainRunningGames -Rows $rows)
    Write-MainSection 'Laufende Spiele (automatisch geschuetzt)'
    if ($games.Count -gt 0) {
        foreach ($g in $games) { Write-MainInfo ("  - {0} (PID {1}): {2} MB gesamt | erkannt als: {3}" -f $g.DisplayName, $g.PID, (Format-MainMB $g.TotalBytes 1), $g.GameReason) }
    } else { Write-MainInfo '  Keine laufenden Spiele erkannt.' }
    $eligible = @($rows | Where-Object { [bool]$_.Eligible })
    Write-MainSection 'Freigegebene Benutzerprogramme (Kandidaten)'
    if ($eligible.Count -gt 0) {
        $sumEligible = [int64]0
        foreach ($e in $eligible) { $sumEligible += [int64]$e.TotalBytes }
        Write-MainInfo ("  {0} Prozess(e), zusammen {1} MB (dediziert + Shared) - Auswahl erfolgt ueber [3], [4] oder [5]." -f $eligible.Count, (Format-MainMB $sumEligible 1))
        Show-MainGroups -Groups @(ConvertTo-MainGroupsFromRows -Rows $eligible)
    } else { Write-MainInfo '  Keine freigegebenen Benutzerprogramme mit GPU-Speicher gefunden.' }
    $protectedCount = @($rows | Where-Object { -not [bool]$_.Eligible }).Count
    Write-MainInfo ("Geschuetzte/unbekannte Prozesse: {0} (unbekannte Prozesse bleiben immer geschuetzt)." -f $protectedCount)
    $hags = Get-MainField $adapters 'Hags' $null
    if ($null -ne $hags -and [bool](Get-MainField $hags 'Available' $false)) { Write-MainInfo ("Hardwarebeschleunigte GPU-Planung (HAGS): " + [string](Get-MainField $hags 'Note' '')) }
    Write-CleanStarLog -LogDir $script:LogDir -Level INFO -Message ("Analyse: Quelle={0}; belegt dediziert={1} MB; Shared={2} MB; Prozesse={3}; freigegeben={4}" -f $snap.Source, (Format-MainMB $snap.Totals.TotalDedicatedUsedBytes 1), (Format-MainMB $snap.Totals.TotalSharedUsedBytes 1), $rows.Count, $eligible.Count)
    return $true
}

function Invoke-MainTopConsumers {
    Write-MainSection 'Groesste VRAM-Verbraucher'
    $adapters = Get-CleanStarAdapterInfo
    $snap = Get-MainSnapshot -AdaptersInfo $adapters
    if ($null -eq $snap -or -not [bool]$snap.Available) { Write-MainWarn 'Keine GPU-Messdaten verfuegbar.'; return }
    Show-MainTotals -Snapshot $snap
    $rows = @(Get-CleanStarProcessAnalysis -Config $script:Config -Snapshot $snap -AdaptersInfo $adapters)
    $n = [int]$script:Config.Settings.TopCount
    if ($n -lt 1) { $n = 20 }
    $top = @($rows | Select-Object -First $n)
    Write-MainInfo ("Top {0} Prozesse nach gesamtem GPU-Speicher (dediziert + Shared):" -f $top.Count)
    Show-MainProcessRows -Rows $top
    $hw = @($snap.Adapters | Where-Object { -not [bool]$_.IsSoftware })
    if ($hw.Count -gt 1) {
        Write-MainSection 'Verteilung je Grafikadapter'
        foreach ($a in $hw) {
            Write-MainInfo ("  - {0} ({1}): belegt {2} MB von {3} MB, Shared {4} MB, GPU {5} %" -f $a.Name, $a.Vendor, (Format-MainMB $a.DedicatedUsedBytes 0), (Format-MainMB $a.DedicatedTotalBytes 0), (Format-MainMB $a.SharedUsedBytes 0), ([double]$a.EngineUtilPct).ToString('0.0'))
        }
    }
    $withAdapters = @($rows | Where-Object { @($_.Adapters).Count -gt 1 } | Select-Object -First 5)
    if ($withAdapters.Count -gt 0) {
        Write-MainInfo 'Prozesse mit GPU-Speicher auf mehreren Adaptern:'
        foreach ($r in $withAdapters) { Write-MainInfo ("  - {0} (PID {1}): {2}" -f $r.DisplayName, $r.PID, (@($r.Adapters) -join ', ')) }
    }
}

function Invoke-MainBrowserMenu {
    Write-MainSection 'Browser-Bereinigung'
    $adapters = Get-CleanStarAdapterInfo
    $before = Get-MainSnapshot -AdaptersInfo $adapters
    if ($null -eq $before -or -not [bool]$before.Available) { Write-MainWarn 'Keine GPU-Messdaten verfuegbar.'; return }
    $rows = @(Get-CleanStarProcessAnalysis -Config $script:Config -Snapshot $before -AdaptersInfo $adapters)
    $overview = @(Get-CleanStarBrowserOverview -Rows $rows)
    if ($overview.Count -eq 0) { Write-MainInfo 'Keine laufenden, freigegebenen Browser erkannt.'; return }
    Show-MainTotals -Snapshot $before
    Write-MainInfo 'Browser nach GPU-Speicherverbrauch (alle Prozesse einer Browser-Familie summiert):'
    $items = New-Object System.Collections.ArrayList
    $i = 1
    foreach ($g in $overview) {
        [void]$items.Add([PSCustomObject]@{
            Nr = $i; Browser = Limit-MainText ([string]$g.DisplayName) 24; Prozesse = [int]$g.ProcessCount;
            Fenster = [int]$g.WindowCount; Hintergrund = [int]$g.BackgroundCount;
            'Ded. MB' = [math]::Round([double]$g.DedicatedBytes / 1MB, 1); 'Shared MB' = [math]::Round([double]$g.SharedBytes / 1MB, 1);
            'Gesamt MB' = [math]::Round([double]$g.TotalBytes / 1MB, 1); 'GPU %' = [math]::Round([double]$g.EngineUtilPct, 1)
        })
        $i++
    }
    Write-Host (($items | Format-Table -AutoSize | Out-String -Width 220).TrimEnd())
    Write-MainSection 'Browser-Hinweise'
    foreach ($g in $overview) {
        $adv = Get-CleanStarBrowserAdvice -NameKey ([string]$g.NameKey)
        Write-MainInfo ("  {0}:" -f $g.DisplayName)
        Write-MainInfo ("    Einstellungen: {0}" -f [string]$adv.Settings)
        Write-MainInfo ("    Hardwarebeschleunigung: {0}" -f [string]$adv.HardwareAcceleration)
        Write-MainInfo ("    Hintergrundbetrieb: {0}" -f [string]$adv.Background)
        if ([int]$g.BackgroundCount -gt 0) {
            Write-MainInfo ("    {0} Hintergrundprozess(e) ohne eigenes Fenster erkannt (z. B. Erweiterungen, Renderer, Hintergrundmodus)." -f [int]$g.BackgroundCount)
        }
    }
    Write-MainInfo 'Hinweis: Diese Hinweise sind Empfehlungen fuer die Browser-Einstellungen. Das Tool aendert keine Browser-Konfiguration.'
    $bg = @($rows | Where-Object { [string]$_.Category -eq 'Browser' -and [bool]$_.Eligible -and -not [bool]$_.HasWindow } | Select-Object -First 12)
    if ($bg.Count -gt 0) {
        Write-MainSection 'Nicht benoetigte Browser-Hintergrundprozesse (Auswahl)'
        foreach ($b in $bg) { Write-MainInfo ("  - {0} (PID {1}): {2} MB | {3}" -f $b.DisplayName, $b.PID, (Format-MainMB $b.TotalBytes 1), [string]$b.Note) }
    }
    Invoke-MainGroupCleanup -ProfileLabel 'Browser' -ActionMode 'Close' -Groups $overview -Before $before -Rows $rows -BrowserFlow
}

function Invoke-MainBackgroundMenu {
    Write-MainSection 'Hintergrundprogramme analysieren'
    $adapters = Get-CleanStarAdapterInfo
    $before = Get-MainSnapshot -AdaptersInfo $adapters
    if ($null -eq $before -or -not [bool]$before.Available) { Write-MainWarn 'Keine GPU-Messdaten verfuegbar.'; return }
    $rows = @(Get-CleanStarProcessAnalysis -Config $script:Config -Snapshot $before -AdaptersInfo $adapters)
    Show-MainTotals -Snapshot $before
    $bgRows = @($rows | Where-Object { [bool]$_.Eligible -and [string]$_.Category -ne 'Browser' })
    $groups = @(ConvertTo-MainGroupsFromRows -Rows $bgRows)
    if ($groups.Count -eq 0) { Write-MainInfo 'Keine freigegebenen Hintergrundprogramme mit GPU-Speicher gefunden.'; return }
    $total = [int64]0
    foreach ($g in $groups) { $total += [int64]$g.TotalBytes }
    Write-MainInfo ("Freigegebene Hintergrundprogramme (ohne Browser): {0} App(s), zusammen {1} MB." -f $groups.Count, (Format-MainMB $total 1))
    $notes = @($groups | Where-Object { ([string]$_.Category -eq 'Launcher' -or [string]$_.Category -eq 'RgbMonitoring') } | Select-Object -First 4)
    foreach ($nGroup in $notes) { Write-MainInfo ("  Hinweis {0}: {1}" -f $nGroup.DisplayName, [string]$nGroup.Note) }
    Invoke-MainGroupCleanup -ProfileLabel 'Hintergrundprogramme' -ActionMode 'Close' -Groups $groups -Before $before -Rows $rows
}

function Invoke-MainOverlayMenu {
    Write-MainSection 'Overlays und Aufnahmeprogramme'
    $adapters = Get-CleanStarAdapterInfo
    $before = Get-MainSnapshot -AdaptersInfo $adapters
    if ($null -eq $before -or -not [bool]$before.Available) { Write-MainWarn 'Keine GPU-Messdaten verfuegbar.'; return }
    $rows = @(Get-CleanStarProcessAnalysis -Config $script:Config -Snapshot $before -AdaptersInfo $adapters)
    Show-MainTotals -Snapshot $before
    $ovRows = @($rows | Where-Object { [string]$_.Category -eq 'OverlayCapture' })
    if ($ovRows.Count -eq 0) {
        Write-MainInfo 'Keine bekannten Overlay- oder Aufnahmeprozesse aktiv.'
    } else {
        $items = New-Object System.Collections.ArrayList
        foreach ($r in $ovRows) {
            [void]$items.Add([PSCustomObject]@{
                Anwendung = Limit-MainText ([string]$r.DisplayName) 26; PID = [int]$r.PID;
                'Ded. MB' = [math]::Round([double]$r.DedicatedBytes / 1MB, 1); 'Shared MB' = [math]::Round([double]$r.SharedBytes / 1MB, 1);
                Status = Limit-MainText ([string]$r.StatusLabel) 26; Hinweis = Limit-MainText ([string]$r.Note) 52
            })
        }
        Write-Host (($items | Format-Table -AutoSize | Out-String -Width 240).TrimEnd())
    }
    Write-MainInfo 'Geschuetzte Overlays von Windows/NVIDIA/AMD (z. B. Xbox Game Bar, NVIDIA Overlay, AMD Overlay) werden niemals beendet. Deaktivierung nur ueber die jeweilige App oder Windows-Einstellungen (Gaming -> Captures).'
    $eligible = @($ovRows | Where-Object { [bool]$_.Eligible })
    $groups = @(ConvertTo-MainGroupsFromRows -Rows $eligible)
    if ($groups.Count -eq 0) { Write-MainInfo 'Keine frei schliessbaren Overlay-/Aufnahmeprogramme aktiv.'; return }
    Invoke-MainGroupCleanup -ProfileLabel 'Overlays/Aufnahme' -ActionMode 'Close' -Groups $groups -Before $before -Rows $rows
}

function Invoke-MainRecommendationsMenu {
    Write-MainSection 'GPU-Optimierungsempfehlungen'
    $adapters = Get-CleanStarAdapterInfo
    $snap = Get-MainSnapshot -AdaptersInfo $adapters
    if ($null -eq $snap -or -not [bool]$snap.Available) { Write-MainWarn 'Keine GPU-Messdaten verfuegbar.'; return }
    $rows = @(Get-CleanStarProcessAnalysis -Config $script:Config -Snapshot $snap -AdaptersInfo $adapters)
    $recs = @(Get-CleanStarRecommendations -Config $script:Config -Snapshot $snap -Rows $rows -AdaptersInfo $adapters)
    $i = 1
    foreach ($r in $recs) {
        $color = switch ([string]$r.Priority) { 'Hoch' { 'Red' } 'Mittel' { 'Yellow' } default { 'Gray' } }
        Write-Host ("[{0}] ({1}) {2}" -f $i, [string]$r.Priority, [string]$r.Title) -ForegroundColor $color
        Write-Host ("     " + [string]$r.Detail)
        $i++
    }
    Write-CleanStarLog -LogDir $script:LogDir -Level INFO -Message ("Empfehlungen ausgegeben: {0}" -f $recs.Count)
}

# -----------------------------------------------------------------------------
# Hersteller-Diagnose (AMD / NVIDIA / Intel) - nur lesend, optionale Tools
# -----------------------------------------------------------------------------
function Invoke-MainVendorDiagnostics {
    param([ValidateSet('AMD', 'NVIDIA', 'Intel')] [string]$Vendor)
    Write-MainSection ("{0}-GPU-Diagnose" -f $Vendor)
    $adaptersInfo = Get-CleanStarAdapterInfo -Refresh
    $all = @(Get-MainField $adaptersInfo 'Adapters' @())
    $vendorAdapters = @($all | Where-Object { [string]$_.Vendor -ieq $Vendor -and -not [bool]$_.IsSoftware })
    if ($vendorAdapters.Count -eq 0) {
        Write-MainInfo ("Keine {0}-Grafikadapter erkannt. Erkannte Adapter:" -f $Vendor)
        foreach ($a in $all) {
            $suffix = if ([bool]$a.IsSoftware) { ' [Software]' } else { '' }
            Write-MainInfo ("  - [{0}] {1}: {2}{3}" -f [string]$a.Index, [string]$a.Name, [string]$a.Vendor, $suffix)
        }
    } else {
        $snap = Get-MainSnapshot -AdaptersInfo $adaptersInfo
        foreach ($a in $vendorAdapters) {
            Write-MainSection ("Adapter: " + [string]$a.Name)
            Write-MainInfo ("  Hersteller: {0} | Vendor-ID: 0x{1:X4} | Device-ID: 0x{2:X4} | LUID: {3}" -f [string]$a.Vendor, [int]$a.VendorId, [int]$a.DeviceId, $(if ([string]$a.LuidKey) { [string]$a.LuidKey } else { 'unbekannt' }))
            Write-MainInfo ("  Treiber: {0} | Datum: {1} | Status: {2}" -f [string]$a.DriverVersion, [string]$a.DriverDate, [string]$a.Status)
            Write-MainInfo ("  PNP-ID: {0}" -f [string]$a.PnpDeviceId)
            Write-MainInfo ("  VRAM: DXGI nutzbar {0} MB | Registry {1} MB | Shared-Limit {2} MB" -f (Format-MainMB $a.DedicatedTotalBytes 0), (Format-MainMB $a.RegistryTotalBytes 0), (Format-MainMB $a.SharedTotalBytes 0))
            $sa = $null
            if ($null -ne $snap -and [bool]$snap.Available) {
                foreach ($cand in @($snap.Adapters)) { if ([string]$cand.LuidKey -ieq [string]$a.LuidKey -and [string]$a.LuidKey) { $sa = $cand; break } }
                if ($null -eq $sa) { foreach ($cand in @($snap.Adapters)) { if ([string]$cand.Name -eq [string]$a.Name) { $sa = $cand; break } } }
            }
            if ($null -ne $sa) {
                $freeTxt = if ($null -ne $sa.DedicatedFreeBytes) { Format-MainMB $sa.DedicatedFreeBytes 0 } else { 'n/a' }
                Write-MainInfo ("  Aktuelle Nutzung: belegt {0} MB | frei {1} MB | Shared belegt {2} MB | GPU-Auslastung {3} %" -f (Format-MainMB $sa.DedicatedUsedBytes 0), $freeTxt, (Format-MainMB $sa.SharedUsedBytes 0), ([double]$sa.EngineUtilPct).ToString('0.0'))
                if ([string]$a.LuidKey -and $null -ne $snap.ProcessesByPid) {
                    $per = New-Object System.Collections.ArrayList
                    foreach ($pk in @($snap.ProcessesByPid.Keys)) {
                        $pd = $snap.ProcessesByPid[$pk]
                        if ($null -eq $pd.Adapters) { continue }
                        foreach ($ak in @($pd.Adapters.Keys)) {
                            if ([string]$ak -ieq [string]$a.LuidKey) {
                                $ad = $pd.Adapters[$ak]
                                $bytes = [int64]$ad.DedicatedBytes + [int64]$ad.SharedBytes
                                [void]$per.Add(@{ PID = [int]$pk; Bytes = $bytes })
                                break
                            }
                        }
                    }
                    $topPer = @($per.ToArray() | Sort-Object -Property @{ Expression = { $_.Bytes }; Descending = $true } | Select-Object -First 8)
                    if ($topPer.Count -gt 0) {
                        Write-MainInfo '  Top-Prozesse auf diesem Adapter:'
                        foreach ($tp in $topPer) {
                            $pname = "PID $($tp.PID)"
                            try { $pname = (Get-Process -Id ([int]$tp.PID) -ErrorAction Stop).ProcessName } catch { }
                            Write-MainInfo ("    - {0} (PID {1}): {2} MB" -f $pname, $tp.PID, (Format-MainMB $tp.Bytes 1))
                        }
                    }
                }
            } else { Write-MainInfo '  Aktuelle Nutzung: keine Messdaten verfuegbar.' }
        }
        $hags = Get-MainField $adaptersInfo 'Hags' $null
        if ($null -ne $hags) { Write-MainInfo ("HAGS: " + [string](Get-MainField $hags 'Note' 'unbekannt')) }
        $tdr = Get-CleanStarTdrEvents -Days 7
        if ([bool](Get-MainField $tdr 'Available' $false)) {
            Write-MainInfo ("TDR-Ereignisse (Anzeigetreiber-Reset, Event-ID 4101, letzte 7 Tage): {0}" -f [int]$tdr.Count)
            $k = 0
            foreach ($ev in @($tdr.Events)) {
                if ($k -ge 3) { break }
                Write-MainInfo ("  - {0}: {1}" -f (Format-MainTime (Get-MainField $ev 'TimeCreated' $null)), (Limit-MainText ([string](Get-MainField $ev 'Message' '')) 140))
                $k++
            }
        } else { Write-MainInfo ("TDR-Ereignisse nicht lesbar: " + [string](Get-MainField $tdr 'Error' 'unbekannt')) }
    }

    switch ($Vendor) {
        'AMD' {
            Write-MainInfo 'AMD-Hinweis: Hauptquelle sind die Windows-WDDM-GPU-Counter (dediziert/Shared/Engine) und DXGI. ADLX/AMD-Software wird nicht veraendert.'
            $rs = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -ieq 'RadeonSoftware' })
            if ($rs.Count -gt 0) { Write-MainInfo ("AMD Radeon Software laeuft (PID {0}) - geschuetzte Herstellerkomponente." -f (($rs | ForEach-Object { $_.Id }) -join ', ')) }
            else { Write-MainInfo 'AMD Radeon Software laeuft nicht.' }
            $tool = Find-CleanStarVendorTool -Name 'amd-smi'
            if ($tool) {
                Write-MainInfo ("amd-smi gefunden: {0} - ergaenzende Abfrage (amd-smi --version)..." -f $tool)
                $res = Invoke-CleanStarExternalTool -FilePath $tool -Arguments '--version' -TimeoutSec 8
                if ([bool]$res.Success) { foreach ($l in @(([string]$res.Output) -split "`r?`n" | Where-Object { $_.Trim() } | Select-Object -First 5)) { Write-MainInfo ("  " + $l.Trim()) } }
                elseif ([bool]$res.TimedOut) { Write-MainWarn '  amd-smi hat nicht innerhalb von 8 s geantwortet.' }
                else { Write-MainInfo ("  amd-smi-Abfrage ohne Erfolg (Exitcode {0})." -f [string]$res.ExitCode) }
            } else { Write-MainInfo 'amd-smi nicht gefunden (optional, nicht erforderlich).' }
        }
        'NVIDIA' {
            $tool = Find-CleanStarVendorTool -Name 'nvidia-smi'
            if ($tool) {
                Write-MainInfo ("nvidia-smi gefunden: {0} - ergaenzende Abfrage..." -f $tool)
                $query = '--query-gpu=index,name,driver_version,memory.total,memory.used,memory.free,utilization.gpu,temperature.gpu,power.draw --format=csv,noheader,nounits'
                $res = Invoke-CleanStarExternalTool -FilePath $tool -Arguments $query -TimeoutSec 8
                if ([bool]$res.Success) {
                    $lines = @(([string]$res.Output) -split "`r?`n" | Where-Object { $_.Trim() })
                    if ($lines.Count -eq 0) { Write-MainInfo '  nvidia-smi lieferte keine Zeilen.' }
                    foreach ($l in $lines) {
                        $p = @($l -split ',' | ForEach-Object { $_.Trim() })
                        if ($p.Count -ge 8) { Write-MainInfo ("  GPU {0}: {1} | Treiber {2} | Speicher belegt/gesamt {3}/{4} MB | frei {5} MB | GPU {6} % | Temp {7} C | Leistung {8}" -f $p[0], $p[1], $p[2], $p[4], $p[3], $p[5], $p[6], $p[7], $(if ($p.Count -ge 9) { $p[8] } else { 'n/a' })) }
                        else { Write-MainInfo ("  " + $l) }
                    }
                } elseif ([bool]$res.TimedOut) { Write-MainWarn '  nvidia-smi hat nicht innerhalb von 8 s geantwortet.' }
                else { Write-MainInfo ("  nvidia-smi-Abfrage ohne Erfolg (Exitcode {0}): {1}" -f [string]$res.ExitCode, (Limit-MainText ([string]$res.Error) 160)) }
            } else { Write-MainInfo 'nvidia-smi nicht gefunden (optional, nicht erforderlich). Windows-WDDM-Counter und DXGI bleiben Hauptquelle.' }
        }
        'Intel' {
            $tool = Find-CleanStarVendorTool -Name 'xpu-smi'
            if ($tool) {
                Write-MainInfo ("xpu-smi gefunden: {0} - ergaenzende Abfrage (discovery)..." -f $tool)
                $res = Invoke-CleanStarExternalTool -FilePath $tool -Arguments 'discovery' -TimeoutSec 8
                if ([bool]$res.Success) { foreach ($l in @(([string]$res.Output) -split "`r?`n" | Where-Object { $_.Trim() } | Select-Object -First 12)) { Write-MainInfo ("  " + (Limit-MainText $l 180)) } }
                elseif ([bool]$res.TimedOut) { Write-MainWarn '  xpu-smi hat nicht innerhalb von 8 s geantwortet.' }
                else { Write-MainInfo ("  xpu-smi-Abfrage ohne Erfolg (Exitcode {0}): {1}" -f [string]$res.ExitCode, (Limit-MainText ([string]$res.Error) 160)) }
            } else { Write-MainInfo 'xpu-smi nicht gefunden (optional, nicht erforderlich). Windows-WDDM-Counter und DXGI bleiben Hauptquelle.' }
            Write-MainInfo 'Intel-Hinweis: Integrierte Intel-GPUs nutzen ueberwiegend Shared-Speicher. Shared-Belegung ist deshalb kein reiner VRAM-Gewinn.'
        }
    }
    Write-CleanStarLog -LogDir $script:LogDir -Level INFO -Message ("Hersteller-Diagnose ausgefuehrt: " + $Vendor)
}

# -----------------------------------------------------------------------------
# Listenverwaltung ([12] Benutzerdefiniert / [13] Geschuetzt)
# -----------------------------------------------------------------------------
function Show-MainNamedList {
    param([string[]]$Items, [string]$EmptyText)
    $list = @($Items)
    if ($list.Count -eq 0) { Write-MainInfo ("  " + $EmptyText); return }
    $i = 1
    foreach ($it in $list) { Write-MainInfo ("  [{0}] {1}" -f $i, $it); $i++ }
}

function Invoke-MainListMenu {
    param([ValidateSet('AllowedApps', 'ProtectedApps')] [string]$ListName)
    $isProtected = ($ListName -eq 'ProtectedApps')
    $title = if ($isProtected) { 'Geschuetzte Prozesse verwalten (ProtectedApps)' } else { 'Benutzerdefinierte Prozessliste verwalten (AllowedApps)' }
    while (-not $script:InputEof) {
        Write-MainSection $title
        if ($isProtected) { Write-MainInfo 'Eigene Schutzregeln ergaenzen die integrierten Schutzlisten. Integrierte Schutzregeln koennen nicht aufgehoben werden.' }
        else { Write-MainInfo 'Eigene Freigaben gelten nur fuer benannte Prozesse; integrierte Schutzregeln, Spiele und unbekannte Prozesse bleiben geschuetzt. Schutzliste hat Vorrang.' }
        Write-MainInfo 'Aktuelle Liste:'
        Show-MainNamedList -Items @($script:Config[$ListName]) -EmptyText '(leer)'
        Write-MainInfo ''
        Write-MainInfo '  [1] Hinzufuegen'
        Write-MainInfo '  [2] Entfernen'
        Write-MainInfo '  [3] Liste leeren'
        if ($isProtected) { Write-MainInfo '  [4] Integrierte Schutzregeln anzeigen' }
        Write-MainInfo '  [0] Zurueck'
        $choice = Read-MainLine -Prompt 'Auswahl: '
        if ($null -eq $choice) { return }
        switch ($choice.Trim()) {
            '1' {
                $raw = Read-MainLine -Prompt 'Prozessname (z. B. chrome oder C:\Pfad\app.exe, leer = Abbruch): '
                if ($null -eq $raw) { return }
                if ([string]::IsNullOrWhiteSpace($raw)) { Write-MainInfo 'Abgebrochen.'; continue }
                $norm = ConvertTo-CleanStarProcessName -Name $raw
                if ($null -eq $norm) { Write-MainWarn 'Ungueltiger Prozessname (Sonderzeichen oder leer).'; continue }
                $current = @($script:Config[$ListName])
                if ($current -contains $norm) { Write-MainInfo ("'{0}' ist bereits in der Liste." -f $norm); continue }
                if (-not $isProtected) {
                    $ctx = Get-CleanStarSafetyContext -Config $script:Config
                    $blocked = $false
                    if ($ctx.ProtectedNameSet.ContainsKey($norm)) { $blocked = $true }
                    foreach ($pat in @($ctx.ProtectedPatterns)) { if ($norm -match $pat) { $blocked = $true; break } }
                    if ($ctx.CatalogIndex.ContainsKey($norm) -and -not [bool]$ctx.CatalogIndex[$norm].Eligible) { $blocked = $true }
                    if ($blocked) { Write-MainWarn ("'{0}' ist durch eine integrierte Schutzregel geschuetzt und kann nicht freigegeben werden." -f $norm); continue }
                    if (@($script:Config.ProtectedApps) -contains $norm) { Write-MainWarn ("'{0}' steht auf der Schutzliste. Schutz hat Vorrang." -f $norm); continue }
                    if ($ctx.GameSet.ContainsKey($norm)) { Write-MainWarn ("'{0}' ist als Spiel bekannt und wird niemals beendet." -f $norm); continue }
                } else {
                    if (@($script:Config.AllowedApps) -contains $norm) {
                        $newAllowed = @($script:Config.AllowedApps | Where-Object { $_ -ne $norm })
                        $script:Config.AllowedApps = @($newAllowed)
                        Write-MainInfo ("'{0}' wurde aus der Freigabeliste entfernt (Schutz hat Vorrang)." -f $norm)
                    }
                }
                $newList = @($current + $norm | Sort-Object -Unique)
                $script:Config[$ListName] = @($newList)
                if (Save-MainConfig) { Write-MainOk ("'{0}' wurde hinzugefuegt." -f $norm) }
                Write-CleanStarLog -LogDir $script:LogDir -Level ACTION -Message ("Liste {0}: hinzugefuegt '{1}'" -f $ListName, $norm)
            }
            '2' {
                $current = @($script:Config[$ListName])
                if ($current.Count -eq 0) { Write-MainInfo 'Liste ist leer.'; continue }
                $raw = Read-MainLine -Prompt 'Nummer oder Prozessname zum Entfernen (leer = Abbruch): '
                if ($null -eq $raw) { return }
                if ([string]::IsNullOrWhiteSpace($raw)) { Write-MainInfo 'Abgebrochen.'; continue }
                $t = $raw.Trim().ToLowerInvariant()
                $target = $null
                if ($t -match '^\d+$') {
                    $idx = [int]$t
                    if ($idx -ge 1 -and $idx -le $current.Count) { $target = [string]$current[$idx - 1] }
                } else {
                    $norm = ConvertTo-CleanStarProcessName -Name $t
                    if ($null -ne $norm -and ($current -contains $norm)) { $target = $norm }
                }
                if ($null -eq $target) { Write-MainWarn 'Eintrag nicht gefunden.'; continue }
                $newList = @($current | Where-Object { $_ -ne $target })
                $script:Config[$ListName] = @($newList)
                if (Save-MainConfig) { Write-MainOk ("'{0}' wurde entfernt." -f $target) }
                Write-CleanStarLog -LogDir $script:LogDir -Level ACTION -Message ("Liste {0}: entfernt '{1}'" -f $ListName, $target)
            }
            '3' {
                $current = @($script:Config[$ListName])
                if ($current.Count -eq 0) { Write-MainInfo 'Liste ist bereits leer.'; continue }
                if ($script:InputEof) { return }
                if (-not (Read-MainConfirm -Prompt ("Gesamte Liste ({0} Eintrag/Eintraege) wirklich leeren?" -f $current.Count))) { Write-MainInfo 'Abgebrochen.'; continue }
                $script:Config[$ListName] = @()
                if (Save-MainConfig) { Write-MainOk 'Liste geleert.' }
                Write-CleanStarLog -LogDir $script:LogDir -Level ACTION -Message ("Liste {0}: geleert" -f $ListName)
            }
            '4' {
                if (-not $isProtected) { Write-MainWarn 'Unbekannte Auswahl.'; continue }
                $names = @(Get-CleanStarBuiltInProtectedNames)
                $pats = @(Get-CleanStarProtectedPatterns)
                Write-MainSection 'Integrierte Schutzregeln (nicht aufhebbar)'
                Write-MainInfo ("Geschuetzte Prozessnamen ({0}): " -f $names.Count)
                for ($start = 0; $start -lt $names.Count; $start += 8) {
                    $end = [math]::Min($start + 7, $names.Count - 1)
                    Write-MainInfo ("  " + (($names[$start..$end]) -join ', '))
                }
                Write-MainInfo ("Schutzmuster ({0}):" -f $pats.Count)
                foreach ($p in $pats) { Write-MainInfo ("  " + $p) }
                Write-MainInfo 'Zusaetzlich geschuetzt: eigene Sitzung, andere Windows-Sitzungen, Windows-Pfade (%SystemRoot%, WindowsApps), Spiele, unbekannte Prozesse.'
            }
            default { return }
        }
    }
}

# -----------------------------------------------------------------------------
# Vorher/Nachher-Vergleich anzeigen ([14])
# -----------------------------------------------------------------------------
function Invoke-MainComparisonMenu {
    Write-MainSection 'VRAM-Verbrauch vor und nach der Bereinigung'
    $last = Get-CleanStarLastComparison -LogDir $script:LogDir
    if ($null -eq $last) {
        Write-MainInfo 'Noch kein gespeicherter Vergleich vorhanden.'
        Write-MainInfo 'Ein Vergleich wird nach jeder Bereinigung ueber [3], [4] oder [5] automatisch erstellt und gespeichert.'
    } else {
        Write-MainInfo 'Letzter gespeicherter Vergleich:'
        Show-MainComparison -Comparison $last
    }
    Write-MainSection 'Aktueller GPU-Speicherstand'
    $snap = Get-MainSnapshot
    if ($null -ne $snap -and [bool]$snap.Available) { Show-MainTotals -Snapshot $snap } else { Write-MainWarn '  Keine aktuellen Messdaten verfuegbar.' }
}

# -----------------------------------------------------------------------------
# Einstellungen ([15])
# -----------------------------------------------------------------------------
function Read-MainIntSetting {
    param([string]$Label, [int]$Current, [int]$Min, [int]$Max)
    $line = Read-MainLine -Prompt ("{0} [{1}] (leer = unveraendert): " -f $Label, $Current)
    if ($null -eq $line) { return $null }
    if ([string]::IsNullOrWhiteSpace($line)) { return $Current }
    $n = 0
    if (-not [int]::TryParse($line.Trim(), [ref]$n)) { Write-MainWarn 'Ungueltige Zahl - Wert bleibt unveraendert.'; return $null }
    if ($n -lt $Min -or $n -gt $Max) { Write-MainWarn ("Wert muss zwischen {0} und {1} liegen - Wert bleibt unveraendert." -f $Min, $Max); return $null }
    return $n
}

function Read-MainBoolSetting {
    param([string]$Label, [bool]$Current)
    $curText = if ($Current) { 'ja' } else { 'nein' }
    $line = Read-MainLine -Prompt ("{0} [{1}] (j/nein, leer = unveraendert): " -f $Label, $curText)
    if ($null -eq $line) { return $null }
    $t = $line.Trim().ToLowerInvariant()
    if (-not $t) { return $Current }
    if ($t -in @('j', 'ja', 'y', 'yes', 'true', '1', 'an')) { return $true }
    if ($t -in @('n', 'nein', 'no', 'false', '0', 'aus')) { return $false }
    Write-MainWarn 'Ungueltige Eingabe (j oder n) - Wert bleibt unveraendert.'
    return $null
}

function Invoke-MainEditProfile {
    param([string]$ProfileName)
    $p = $script:Config.Profiles[$ProfileName]
    Write-MainSection ("Profil bearbeiten: " + $ProfileName)
    Write-MainInfo 'Enter = unveraendert lassen.'
    $line = Read-MainLine -Prompt ("Beschreibung [{0}]: " -f [string]$p.Description)
    if ($null -eq $line) { return }
    if (-not [string]::IsNullOrWhiteSpace($line)) { $p.Description = $line.Trim() }

    $v = Read-MainIntSetting -Label 'MinCandidateMB (Mindest-VRAM pro App)' -Current ([int]$p.MinCandidateMB) -Min 1 -Max 100000
    if ($script:InputEof) { return }
    if ($null -ne $v) { $p.MinCandidateMB = [int]$v }

    Write-MainInfo ("Aktionsmodus [{0}] - 1=Analyze (nur analysieren), 2=Suggest (vorschlagen), 3=Close (regulaer schliessen):" -f [string]$p.ActionMode)
    $line = Read-MainLine -Prompt 'Auswahl [leer = unveraendert]: '
    if ($null -eq $line) { return }
    $t = $line.Trim().ToLowerInvariant()
    if ($t -in @('1', 'analyze')) { $p.ActionMode = 'Analyze' }
    elseif ($t -in @('2', 'suggest')) { $p.ActionMode = 'Suggest' }
    elseif ($t -in @('3', 'close')) { $p.ActionMode = 'Close' }
    elseif ($t) { Write-MainWarn 'Ungueltiger Modus - bleibt unveraendert.' }

    $cats = @(Get-CleanStarAllCategories)
    Write-MainInfo 'Kategorien:'
    for ($i = 0; $i -lt $cats.Count; $i++) { Write-MainInfo ("  [{0}] {1} ({2})" -f ($i + 1), $cats[$i], (Get-CleanStarCategoryLabel $cats[$i])) }
    Write-MainInfo ("Aktuell: " + (@($p.IncludeCategories) -join ', '))
    $line = Read-MainLine -Prompt 'Kategorien (Nummern oder Namen, kommagetrennt; leer = unveraendert): '
    if ($null -eq $line) { return }
    if (-not [string]::IsNullOrWhiteSpace($line)) {
        $picked = New-Object System.Collections.ArrayList
        $bad = $false
        foreach ($part in @($line -split '[,;]+')) {
            $tok = $part.Trim()
            if (-not $tok) { continue }
            $match = $null
            if ($tok -match '^\d+$') {
                $idx = [int]$tok
                if ($idx -ge 1 -and $idx -le $cats.Count) { $match = $cats[$idx - 1] }
            } else {
                foreach ($c in $cats) { if ($c -ieq $tok) { $match = $c; break } }
            }
            if ($null -eq $match) { $bad = $true; break }
            if (-not $picked.Contains($match)) { [void]$picked.Add($match) }
        }
        if ($bad) { Write-MainWarn 'Ungueltige Kategorie - Kategorien bleiben unveraendert.' }
        elseif ($picked.Count -eq 0) { Write-MainWarn 'Keine Kategorie ausgewaehlt - bleibt unveraendert.' }
        else { $p.IncludeCategories = @($picked.ToArray()) }
    }

    $b = Read-MainBoolSetting -Label 'Launcher nur bei laufendem Spiel beruecksichtigen (RequireGameForLaunchers)' -Current ([bool]$p.RequireGameForLaunchers)
    if ($script:InputEof) { return }
    if ($null -ne $b) { $p.RequireGameForLaunchers = [bool]$b }

    $b = Read-MainBoolSetting -Label 'Nur eindeutig unkritische Apps (OnlySafeProfileApps)' -Current ([bool]$p.OnlySafeProfileApps)
    if ($script:InputEof) { return }
    if ($null -ne $b) { $p.OnlySafeProfileApps = [bool]$b }

    if (Save-MainConfig) { Write-MainOk ("Profil '{0}' gespeichert." -f $ProfileName) }
    Write-CleanStarLog -LogDir $script:LogDir -Level ACTION -Message ("Profil bearbeitet: " + $ProfileName)
}

function Invoke-MainSettingsMenu {
    while (-not $script:InputEof) {
        $s = $script:Config.Settings
        Write-MainSection 'Einstellungen'
        Write-MainInfo ("  [1]  MinReportMB (Anzeige-Schwelle Analyse)        : {0} MB" -f [int]$s.MinReportMB)
        Write-MainInfo ("  [2]  MinCandidateMB (Standard-Schwelle Kandidaten): {0} MB" -f [int]$s.MinCandidateMB)
        Write-MainInfo ("  [3]  TopCount (Anzahl Top-Verbraucher)            : {0}" -f [int]$s.TopCount)
        Write-MainInfo ("  [4]  GracefulTimeoutSec (Wartezeit regulaer)      : {0} s" -f [int]$s.GracefulTimeoutSec)
        Write-MainInfo ("  [5]  MeasurementSettleMs (Wartezeit Messung)      : {0} ms" -f [int]$s.MeasurementSettleMs)
        Write-MainInfo ("  [6]  AllowForceAfterConfirm                       : {0}" -f [string]$s.AllowForceAfterConfirm)
        Write-MainInfo ("  [7]  RequireDoubleConfirmForForce                 : {0}" -f [string]$s.RequireDoubleConfirmForForce)
        Write-MainInfo ("  [8]  ShowWindowTitles                             : {0}" -f [string]$s.ShowWindowTitles)
        Write-MainInfo ("  [9]  LogDirectory                                 : {0}" -f [string]$s.LogDirectory)
        Write-MainInfo ("  [10] Profil bearbeiten (aktiv: {0})" -f [string]$script:Config.ActiveProfile)
        Write-MainInfo '  [11] Aktives Profil wechseln'
        Write-MainInfo '  [0]  Zurueck'
        $choice = Read-MainLine -Prompt 'Auswahl: '
        if ($null -eq $choice) { return }
        $c = $choice.Trim()
        switch ($c) {
            '1' { $v = Read-MainIntSetting -Label 'MinReportMB' -Current ([int]$s.MinReportMB) -Min 1 -Max 100000; if ($null -ne $v) { $s.MinReportMB = [int]$v; if (Save-MainConfig) { Write-MainOk 'Gespeichert.' } } }
            '2' { $v = Read-MainIntSetting -Label 'MinCandidateMB' -Current ([int]$s.MinCandidateMB) -Min 1 -Max 100000; if ($null -ne $v) { $s.MinCandidateMB = [int]$v; if (Save-MainConfig) { Write-MainOk 'Gespeichert.' } } }
            '3' { $v = Read-MainIntSetting -Label 'TopCount' -Current ([int]$s.TopCount) -Min 1 -Max 200; if ($null -ne $v) { $s.TopCount = [int]$v; if (Save-MainConfig) { Write-MainOk 'Gespeichert.' } } }
            '4' { $v = Read-MainIntSetting -Label 'GracefulTimeoutSec' -Current ([int]$s.GracefulTimeoutSec) -Min 1 -Max 120; if ($null -ne $v) { $s.GracefulTimeoutSec = [int]$v; if (Save-MainConfig) { Write-MainOk 'Gespeichert.' } } }
            '5' { $v = Read-MainIntSetting -Label 'MeasurementSettleMs' -Current ([int]$s.MeasurementSettleMs) -Min 0 -Max 10000; if ($null -ne $v) { $s.MeasurementSettleMs = [int]$v; if (Save-MainConfig) { Write-MainOk 'Gespeichert.' } } }
            '6' { $v = Read-MainBoolSetting -Label 'AllowForceAfterConfirm' -Current ([bool]$s.AllowForceAfterConfirm); if ($null -ne $v) { $s.AllowForceAfterConfirm = [bool]$v; if (Save-MainConfig) { Write-MainOk 'Gespeichert.' } } }
            '7' { $v = Read-MainBoolSetting -Label 'RequireDoubleConfirmForForce' -Current ([bool]$s.RequireDoubleConfirmForForce); if ($null -ne $v) { $s.RequireDoubleConfirmForForce = [bool]$v; if (Save-MainConfig) { Write-MainOk 'Gespeichert.' } } }
            '8' { $v = Read-MainBoolSetting -Label 'ShowWindowTitles' -Current ([bool]$s.ShowWindowTitles); if ($null -ne $v) { $s.ShowWindowTitles = [bool]$v; if (Save-MainConfig) { Write-MainOk 'Gespeichert.' } } }
            '9' {
                $line = Read-MainLine -Prompt ("LogDirectory [{0}] (leer = unveraendert): " -f [string]$s.LogDirectory)
                if ($null -eq $line) { return }
                if (-not [string]::IsNullOrWhiteSpace($line)) {
                    $s.LogDirectory = $line.Trim()
                    if (Save-MainConfig) {
                        try { $script:LogDir = Get-CleanStarLogDir -Config $script:Config; Write-MainOk ("Gespeichert. Log-Verzeichnis: " + $script:LogDir) } catch { Write-MainWarn 'Log-Verzeichnis konnte nicht gesetzt werden.' }
                    }
                }
            }
            '10' {
                $names = @('Gaming', 'MaxVRAM', 'Safe', 'Custom')
                Write-MainInfo 'Profile: [1] Gaming, [2] MaxVRAM, [3] Safe, [4] Custom'
                $line = Read-MainLine -Prompt 'Welches Profil bearbeiten? (leer = Abbruch): '
                if ($null -eq $line) { return }
                $sel = $null
                $t = $line.Trim()
                if ($t -match '^[1-4]$') { $sel = $names[[int]$t - 1] }
                else { foreach ($n in $names) { if ($n -ieq $t) { $sel = $n; break } } }
                if ($null -eq $sel) { Write-MainWarn 'Ungueltige Auswahl.'; continue }
                Invoke-MainEditProfile -ProfileName $sel
            }
            '11' {
                $names = @('Gaming', 'MaxVRAM', 'Safe', 'Custom')
                Write-MainInfo 'Profile: [1] Gaming, [2] MaxVRAM, [3] Safe, [4] Custom'
                $line = Read-MainLine -Prompt ("Aktives Profil [{0}] (Nummer oder Name, leer = Abbruch): " -f [string]$script:Config.ActiveProfile)
                if ($null -eq $line) { return }
                $sel = $null
                $t = $line.Trim()
                if ($t -match '^[1-4]$') { $sel = $names[[int]$t - 1] }
                else { foreach ($n in $names) { if ($n -ieq $t) { $sel = $n; break } } }
                if ($null -eq $sel) { Write-MainWarn 'Ungueltige Auswahl.'; continue }
                $script:Config.ActiveProfile = $sel
                if (Save-MainConfig) { Write-MainOk ("Aktives Profil: {0}" -f $sel) }
                Write-CleanStarLog -LogDir $script:LogDir -Level ACTION -Message ("Aktives Profil gewechselt: " + $sel)
            }
            default { return }
        }
    }
}

function Invoke-MainLogsMenu {
    Write-MainSection 'Protokolle'
    $files = @()
    try {
        if ($script:LogDir -and (Test-Path -LiteralPath $script:LogDir)) {
            $files = @(Get-ChildItem -LiteralPath $script:LogDir -Filter 'vram-cleanstar_*.log' -File -ErrorAction SilentlyContinue | Sort-Object -Property LastWriteTime -Descending)
        }
    } catch { $files = @() }
    Write-MainInfo ("  Log-Verzeichnis: " + $script:LogDir)
    if ($files.Count -eq 0) {
        Write-MainInfo '  Noch keine Protokolldateien vorhanden.'
        return
    }
    Write-MainInfo '  Vorhandene Protokolle (neueste zuerst):'
    $i = 1
    foreach ($f in $files) {
        $kb = [math]::Round([double]$f.Length / 1KB, 1)
        Write-MainInfo ("  [{0,2}] {1}  ({2} KB, {3})" -f $i, $f.Name, $kb.ToString('N1'), $f.LastWriteTime.ToString('dd.MM.yyyy HH:mm:ss'))
        $i++
    }
    $todayName = 'vram-cleanstar_{0}.log' -f (Get-Date).ToString('yyyy-MM-dd')
    Write-MainInfo ("  [Enter] Heutiges Protokoll ({0}) bzw. neuestes Protokoll | [0] Zurueck" -f $todayName)
    $line = Read-MainLine -Prompt 'Protokoll waehlen: '
    if ($null -eq $line) { return }
    $t = $line.Trim()
    if ($t -eq '0') { return }
    $selected = $null
    if ($t -eq '') {
        $selected = @($files | Where-Object { $_.Name -ieq $todayName } | Select-Object -First 1)
        if ($selected.Count -eq 0) { $selected = $files[0] } else { $selected = $selected[0] }
    } elseif ($t -match '^\d+$') {
        $idx = [int]$t
        if ($idx -ge 1 -and $idx -le $files.Count) { $selected = $files[$idx - 1] }
        else { Write-MainWarn 'Ungueltige Nummer.'; return }
    } else {
        $match = @($files | Where-Object { $_.Name -ieq $t } | Select-Object -First 1)
        if ($match.Count -gt 0) { $selected = $match[0] } else { Write-MainWarn 'Protokoll nicht gefunden.'; return }
    }
    if ($null -eq $selected) { Write-MainWarn 'Kein Protokoll ausgewaehlt.'; return }
    Write-MainSection ("Letzte 80 Zeilen: " + $selected.Name)
    $lines = @()
    try { $lines = @(Get-Content -LiteralPath $selected.FullName -Tail 80 -Encoding UTF8 -ErrorAction SilentlyContinue) } catch { $lines = @() }
    if ($lines.Count -eq 0) { Write-MainInfo '  (Protokoll ist leer oder nicht lesbar.)'; return }
    foreach ($ln in $lines) { Write-MainInfo ([string]$ln) }
}

# -----------------------------------------------------------------------------
# Hauptmenue und Sitzungsstart
# -----------------------------------------------------------------------------
function Show-MainHeader {
    Write-Host ''
    Write-Host ('=' * 78) -ForegroundColor DarkCyan
    Write-Host ('  ' + $script:AppTitle) -ForegroundColor Cyan
    Write-Host ('=' * 78) -ForegroundColor DarkCyan
    $adminText = if ($script:IsAdmin) { 'ja' } else { 'nein (optional - Analyse funktioniert ohne Admin)' }
    Write-MainInfo ("  Aktives Profil: {0} | PowerShell {1} | Admin: {2}" -f [string]$script:Config.ActiveProfile, $PSVersionTable.PSVersion.ToString(), $adminText)
    if ($script:MinMBOverride -gt 0) { Write-MainInfo ("  Schwellen-Override dieser Sitzung: {0} MB" -f $script:MinMBOverride) }
    Write-MainInfo ("  Konfiguration: " + $script:ConfigPath)
    Write-MainInfo ("  Protokolle:     " + $script:LogDir)
    Write-MainInfo '  Sicherheit: Unbekannte Prozesse, Treiber, Dienste und Spiele bleiben geschuetzt.'
}

function Show-MainMenu {
    Write-MainSection 'Hauptmenue'
    Write-MainInfo '  [1]  Vollstaendige GPU- und VRAM-Analyse'
    Write-MainInfo '  [2]  Groesste VRAM-Verbraucher anzeigen'
    Write-MainInfo '  [3]  Sichere VRAM-Bereinigung (Profil Safe)'
    Write-MainInfo '  [4]  Gaming-Modus aktivieren (Profil Gaming)'
    Write-MainInfo '  [5]  Browser-Bereinigung'
    Write-MainInfo '  [6]  Hintergrundprogramme analysieren'
    Write-MainInfo '  [7]  Overlays und Aufnahmeprogramme erkennen'
    Write-MainInfo '  [8]  GPU-Optimierungsempfehlungen'
    Write-MainInfo '  [9]  AMD-GPU-Diagnose'
    Write-MainInfo '  [10] NVIDIA-GPU-Diagnose'
    Write-MainInfo '  [11] Intel-GPU-Diagnose'
    Write-MainInfo '  [12] Benutzerdefinierte Prozessliste verwalten'
    Write-MainInfo '  [13] Geschuetzte Prozesse verwalten'
    Write-MainInfo '  [14] VRAM-Verbrauch vorher/nachher vergleichen'
    Write-MainInfo '  [15] Einstellungen'
    Write-MainInfo '  [16] Protokolle anzeigen'
    Write-MainInfo '  [0]  Beenden'
}

function Invoke-MainMenuLoop {
    while (-not $script:InputEof) {
        Show-MainHeader
        Show-MainMenu
        $line = Read-MainLine -Prompt 'Auswahl: '
        if ($null -eq $line) { break }
        $c = $line.Trim()
        if ($c -eq '') { continue }
        switch ($c) {
            '1'  { [void](Invoke-MainFullAnalysis); Wait-MainEnter }
            '2'  { Invoke-MainTopConsumers; Wait-MainEnter }
            '3'  { Invoke-MainCleanupFlow -ProfileName 'Safe'; Wait-MainEnter }
            '4'  { Invoke-MainCleanupFlow -ProfileName 'Gaming'; Wait-MainEnter }
            '5'  { Invoke-MainBrowserMenu; Wait-MainEnter }
            '6'  { Invoke-MainBackgroundMenu; Wait-MainEnter }
            '7'  { Invoke-MainOverlayMenu; Wait-MainEnter }
            '8'  { Invoke-MainRecommendationsMenu; Wait-MainEnter }
            '9'  { Invoke-MainVendorDiagnostics -Vendor 'AMD'; Wait-MainEnter }
            '10' { Invoke-MainVendorDiagnostics -Vendor 'NVIDIA'; Wait-MainEnter }
            '11' { Invoke-MainVendorDiagnostics -Vendor 'Intel'; Wait-MainEnter }
            '12' { Invoke-MainListMenu -ListName 'AllowedApps'; Wait-MainEnter }
            '13' { Invoke-MainListMenu -ListName 'ProtectedApps'; Wait-MainEnter }
            '14' { Invoke-MainComparisonMenu; Wait-MainEnter }
            '15' { Invoke-MainSettingsMenu; Wait-MainEnter }
            '16' { Invoke-MainLogsMenu; Wait-MainEnter }
            '0'  { break }
            default { Write-MainWarn ("Unbekannte Auswahl: '{0}'. Bitte 0-16 eingeben." -f (Limit-MainText -Text $c -Max 20)); Wait-MainEnter }
        }
        if ($c -eq '0') { break }
    }
}

# -----------------------------------------------------------------------------
# Sitzungsstart
# -----------------------------------------------------------------------------
$script:ExitCode = 0
$catalogPath = Join-Path $script:ScriptRoot 'VRAM-CleanStar.Catalog.psm1'
$corePath = Join-Path $script:ScriptRoot 'VRAM-CleanStar.Core.psm1'
if (-not (Test-Path -LiteralPath $catalogPath) -or -not (Test-Path -LiteralPath $corePath)) {
    Write-Host ("Fehler: Module fehlen im Ordner " + $script:ScriptRoot) -ForegroundColor Red
    exit 3
}
try {
    Import-Module -Name $catalogPath -Force -ErrorAction Stop
    Import-Module -Name $corePath -Force -ErrorAction Stop
} catch {
    Write-Host ("Fehler beim Laden der Module: " + $_.Exception.Message) -ForegroundColor Red
    exit 3
}

if ([string]::IsNullOrWhiteSpace($ConfigPath)) {
    $script:ConfigPath = Join-Path $script:ScriptRoot 'VRAM-CleanStar.config.json'
} else {
    $cp = $ConfigPath.Trim().Trim('"')
    if ([IO.Path]::IsPathRooted($cp)) {
        $script:ConfigPath = $cp
    } else {
        try { $script:ConfigPath = [IO.Path]::GetFullPath((Join-Path (Get-Location).Path $cp)) } catch { $script:ConfigPath = $cp }
    }
}

try {
    $script:ConfigState = Get-CleanStarConfig -Path $script:ConfigPath
    $script:Config = $script:ConfigState.Config
    if ($null -eq $script:Config) { throw 'Konfiguration konnte nicht geladen werden.' }
    $script:IsAdmin = Test-MainAdmin
    try {
        $script:LogDir = Get-CleanStarLogDir -Config $script:Config
    } catch {
        $script:LogDir = Join-Path $env:TEMP 'vram-cleanstar-logs'
        try { [void](New-Item -ItemType Directory -Path $script:LogDir -Force -ErrorAction Stop) } catch { $script:LogDir = '' }
        Write-MainWarn 'Log-Verzeichnis aus Konfiguration nicht nutzbar - Fallback auf TEMP.'
    }
    if (-not [string]::IsNullOrWhiteSpace($Profile)) { $script:Config.ActiveProfile = $Profile }
    if ($MinMB -gt 0) { $script:MinMBOverride = [int]$MinMB }
    elseif ($MinMB -lt 0) { Write-MainWarn '-MinMB ist negativ und wird ignoriert.' }

    if ($script:LogDir) {
        Write-CleanStarLog -LogDir $script:LogDir -Level INFO -Message ("Sitzung gestartet: {0} | PowerShell {1} | Admin={2} | Profil={3} | MinMBOverride={4} | Config={5}" -f $script:AppTitle, $PSVersionTable.PSVersion.ToString(), $script:IsAdmin, [string]$script:Config.ActiveProfile, $script:MinMBOverride, $script:ConfigPath)
    }
    foreach ($w in @(Get-MainField $script:ConfigState 'Warnings' @())) {
        if ($null -eq $w) { continue }
        Write-MainWarn ("Konfiguration: " + [string]$w)
        if ($script:LogDir) { Write-CleanStarLog -LogDir $script:LogDir -Level WARN -Message ("Konfiguration: " + [string]$w) }
    }
    if (-not [bool](Get-MainField $script:ConfigState 'LoadedFromFile' $false)) {
        Write-MainInfo 'Konfigurationsdatei nicht gefunden - Standardwerte werden verwendet.'
    }

    $didRun = $false
    if ($Analyze) {
        $didRun = $true
        $ok = Invoke-MainFullAnalysis
        if (-not $ok) { $script:ExitCode = 2 }
    }
    if ($Cleanup) {
        $didRun = $true
        Invoke-MainCleanupFlow -ProfileName ([string]$script:Config.ActiveProfile)
    }
    if (-not $didRun) { Invoke-MainMenuLoop }
} catch {
    Write-MainErr ("Schwerwiegender Fehler: " + $_.Exception.Message)
    if ($script:LogDir) {
        Write-CleanStarLog -LogDir $script:LogDir -Level ERROR -Message ("Schwerwiegender Fehler: " + $_.Exception.Message + " | " + $_.ScriptStackTrace)
    }
    if ($script:ExitCode -eq 0) { $script:ExitCode = 1 }
}
if ($script:LogDir) {
    Write-CleanStarLog -LogDir $script:LogDir -Level INFO -Message ("Sitzung beendet. ExitCode=" + $script:ExitCode)
}
exit $script:ExitCode
