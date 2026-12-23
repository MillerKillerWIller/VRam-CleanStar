#Requires -Version 5.1
<#
    VRAM-CleanStar - Core
    GPU-/VRAM-Erfassung (WMI-Performance-Counter, Get-Counter-Fallback, DXGI),
    Prozessanalyse, Schutzarchitektur, sichere Bereinigung, Vergleichsrechnung,
    Empfehlungen und Hersteller-Diagnosehilfen.
    Aendert niemals Registry, Dienste, Treiber oder Systemeinstellungen.
#>

Set-StrictMode -Version 2.0

if (-not (Get-Command -Name 'Get-CleanStarCatalog' -ErrorAction SilentlyContinue)) {
    Import-Module (Join-Path $PSScriptRoot 'VRAM-CleanStar.Catalog.psm1') -Force
}

$script:AppName = 'VRAM-CleanStar'
$script:ConfigSchemaVersion = 2
$script:ModuleRoot = $PSScriptRoot
$script:AdapterInfoCache = $null
$script:InteropAvailable = $null
$script:InteropError = $null

# -----------------------------------------------------------------------------
# Allgemeine Konvertierungs- und Validierungshelfer
# -----------------------------------------------------------------------------
function ConvertTo-CleanStarHashtable {
    param($InputObject)
    if ($null -eq $InputObject) { return $null }
    if ($InputObject -is [System.Collections.IDictionary]) {
        $result = @{}
        foreach ($key in @($InputObject.Keys)) {
            $result[[string]$key] = ConvertTo-CleanStarHashtable -InputObject $InputObject[$key]
        }
        return $result
    }
    if ($InputObject -is [System.Management.Automation.PSCustomObject]) {
        $result = @{}
        foreach ($p in $InputObject.PSObject.Properties) {
            $result[$p.Name] = ConvertTo-CleanStarHashtable -InputObject $p.Value
        }
        return $result
    }
    if (($InputObject -is [System.Collections.IEnumerable]) -and -not ($InputObject -is [string])) {
        $arr = New-Object System.Collections.ArrayList
        foreach ($item in $InputObject) {
            [void]$arr.Add((ConvertTo-CleanStarHashtable -InputObject $item))
        }
        return @($arr.ToArray())
    }
    return $InputObject
}

function ConvertTo-CleanStarProcessName {
    param([string]$Name)
    if ([string]::IsNullOrWhiteSpace($Name)) { return $null }
    $n = $Name.Trim()
    $n = $n.Trim('"')
    $n = $n.Trim()
    if ($n -match '[\\/]') {
        try { $n = [IO.Path]::GetFileName($n) } catch { return $null }
    }
    if ($n -match '\.exe$') { $n = $n.Substring(0, $n.Length - 4) }
    $n = $n.Trim()
    if ($n.Length -lt 1 -or $n.Length -gt 200) { return $null }
    if ($n -match '[\\/:*?"<>|\r\n\t]') { return $null }
    if ($n -match '^\.+$') { return $null }
    return $n.ToLowerInvariant()
}

function ConvertTo-CleanStarProcessNameList {
    param($Values)
    $result = New-Object System.Collections.ArrayList
    $seen = @{}
    foreach ($v in @($Values)) {
        if ($null -eq $v) { continue }
        $n = ConvertTo-CleanStarProcessName -Name ([string]$v)
        if ($null -ne $n -and -not $seen.ContainsKey($n)) {
            $seen[$n] = $true
            [void]$result.Add($n)
        }
    }
    return @($result.ToArray() | Sort-Object)
}

function Format-CleanStarMB {
    param([double]$Bytes, [int]$Decimals = 1)
    return [math]::Round($Bytes / 1MB, $Decimals)
}

# -----------------------------------------------------------------------------
# Konfiguration: laden, validieren, zusammenfuehren, speichern
# -----------------------------------------------------------------------------
function Merge-CleanStarConfig {
    param($Loaded)
    $cfg = Get-CleanStarDefaultConfig
    if ($null -eq $Loaded -or -not ($Loaded -is [System.Collections.IDictionary])) { return $cfg }

    if ($Loaded.ContainsKey('ActiveProfile')) {
        $ap = [string]$Loaded['ActiveProfile']
        if ($cfg.Profiles.ContainsKey($ap)) { $cfg.ActiveProfile = $ap }
    }

    if ($Loaded.ContainsKey('Settings') -and $Loaded['Settings'] -is [System.Collections.IDictionary]) {
        $s = $Loaded['Settings']
        foreach ($k in @('MinReportMB','MinCandidateMB','TopCount','GracefulTimeoutSec','MeasurementSettleMs')) {
            if ($s.ContainsKey($k)) {
                $num = 0
                if ([int]::TryParse([string]$s[$k], [ref]$num)) {
                    switch ($k) {
                        'MinReportMB'         { if ($num -ge 0 -and $num -le 1000000) { $cfg.Settings[$k] = $num } }
                        'MinCandidateMB'      { if ($num -ge 0 -and $num -le 1000000) { $cfg.Settings[$k] = $num } }
                        'TopCount'            { if ($num -ge 1 -and $num -le 500) { $cfg.Settings[$k] = $num } }
                        'GracefulTimeoutSec'  { if ($num -ge 1 -and $num -le 120) { $cfg.Settings[$k] = $num } }
                        'MeasurementSettleMs' { if ($num -ge 0 -and $num -le 30000) { $cfg.Settings[$k] = $num } }
                    }
                }
            }
        }
        foreach ($k in @('AllowForceAfterConfirm','RequireDoubleConfirmForForce','ShowWindowTitles')) {
            if ($s.ContainsKey($k)) {
                $val = $s[$k]
                if ($val -is [bool]) { $cfg.Settings[$k] = $val }
                elseif ([string]$val -match '^(true|false)$') { $cfg.Settings[$k] = ([string]$val -ieq 'true') }
            }
        }
        if ($s.ContainsKey('LogDirectory')) {
            $ld = [string]$s['LogDirectory']
            if (-not [string]::IsNullOrWhiteSpace($ld) -and $ld.IndexOfAny([char[]]@('"','<','>','|','?','*')) -lt 0) {
                $cfg.Settings.LogDirectory = $ld.Trim()
            }
        }
    }

    if ($Loaded.ContainsKey('Profiles') -and $Loaded['Profiles'] -is [System.Collections.IDictionary]) {
        $validCats = Get-CleanStarAllCategories
        foreach ($pname in @($cfg.Profiles.Keys)) {
            if (-not $Loaded['Profiles'].ContainsKey($pname)) { continue }
            $lp = $Loaded['Profiles'][$pname]
            if (-not ($lp -is [System.Collections.IDictionary])) { continue }
            $tp = $cfg.Profiles[$pname]
            if ($lp.ContainsKey('Description') -and -not [string]::IsNullOrWhiteSpace([string]$lp['Description'])) {
                $tp.Description = [string]$lp['Description']
            }
            if ($lp.ContainsKey('MinCandidateMB')) {
                $n = 0
                if ([int]::TryParse([string]$lp['MinCandidateMB'], [ref]$n) -and $n -ge 0 -and $n -le 1000000) { $tp.MinCandidateMB = $n }
            }
            if ($lp.ContainsKey('ActionMode')) {
                $am = [string]$lp['ActionMode']
                if (@('Analyze','Suggest','Close') -contains $am) { $tp.ActionMode = $am }
            }
            if ($lp.ContainsKey('IncludeCategories')) {
                $cats = @()
                foreach ($c in @($lp['IncludeCategories'])) {
                    $cs = ([string]$c).Trim()
                    if ($validCats -contains $cs -and $cats -notcontains $cs) { $cats += $cs }
                }
                $tp.IncludeCategories = $cats
            }
            foreach ($bk in @('RequireGameForLaunchers','OnlySafeProfileApps')) {
                if ($lp.ContainsKey($bk)) {
                    $val = $lp[$bk]
                    if ($val -is [bool]) { $tp[$bk] = $val }
                    elseif ([string]$val -match '^(true|false)$') { $tp[$bk] = ([string]$val -ieq 'true') }
                }
            }
        }
    }

    foreach ($lk in @('AllowedApps','ProtectedApps','GameProcesses')) {
        if ($Loaded.ContainsKey($lk)) {
            $cfg[$lk] = @(ConvertTo-CleanStarProcessNameList -Values $Loaded[$lk])
        }
    }
    return $cfg
}

function Get-CleanStarConfig {
    param([string]$Path)
    $warnings = New-Object System.Collections.ArrayList
    if ([string]::IsNullOrWhiteSpace($Path)) {
        $Path = Join-Path $script:ModuleRoot 'VRAM-CleanStar.config.json'
    }
    $raw = $null
    $loaded = $false
    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        try {
            $text = [IO.File]::ReadAllText($Path, [Text.Encoding]::UTF8)
            if (-not [string]::IsNullOrWhiteSpace($text)) {
                $raw = ConvertTo-CleanStarHashtable -InputObject (ConvertFrom-Json -InputObject $text)
                $loaded = $true
            }
        } catch {
            [void]$warnings.Add("Konfigurationsdatei konnte nicht gelesen werden ($($_.Exception.Message)); Standardwerte werden verwendet.")
            $raw = $null
        }
    } else {
        [void]$warnings.Add("Konfigurationsdatei nicht gefunden: $Path; Standardwerte werden verwendet.")
    }
    $cfg = Merge-CleanStarConfig -Loaded $raw
    return @{ Config = $cfg; Path = $Path; LoadedFromFile = $loaded; Warnings = @($warnings.ToArray()); Error = $null }
}

function Save-CleanStarConfig {
    param([Parameter(Mandatory=$true)]$Config, [Parameter(Mandatory=$true)][string]$Path)
    $merged = Merge-CleanStarConfig -Loaded $Config
    $json = ConvertTo-Json -InputObject $merged -Depth 10
    $dir = Split-Path -Parent $Path
    if ($dir -and -not (Test-Path -LiteralPath $dir -PathType Container)) {
        [void](New-Item -ItemType Directory -Path $dir -Force -ErrorAction Stop)
    }
    $tmp = "$Path.tmp"
    $enc = New-Object System.Text.UTF8Encoding($false)
    [IO.File]::WriteAllText($tmp, $json, $enc)
    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        try { [IO.File]::Replace($tmp, $Path, $null) }
        catch {
            Copy-Item -LiteralPath $tmp -Destination $Path -Force -ErrorAction Stop
            Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
        }
    } else {
        [IO.File]::Move($tmp, $Path)
    }
    return $true
}

# -----------------------------------------------------------------------------
# Protokollierung
# -----------------------------------------------------------------------------
function Get-CleanStarLogDir {
    param($Config)
    $ld = 'logs'
    if ($null -ne $Config -and $Config.ContainsKey('Settings') -and $Config.Settings.ContainsKey('LogDirectory')) {
        $ld = [string]$Config.Settings.LogDirectory
    }
    if ([string]::IsNullOrWhiteSpace($ld)) { $ld = 'logs' }
    if (-not [IO.Path]::IsPathRooted($ld)) { $ld = Join-Path $script:ModuleRoot $ld }
    try {
        if (-not (Test-Path -LiteralPath $ld -PathType Container)) {
            [void](New-Item -ItemType Directory -Path $ld -Force -ErrorAction Stop)
        }
        return $ld
    } catch {
        $fallback = Join-Path $env:LOCALAPPDATA 'VRAM-CleanStar\logs'
        try {
            if (-not (Test-Path -LiteralPath $fallback -PathType Container)) {
                [void](New-Item -ItemType Directory -Path $fallback -Force -ErrorAction Stop)
            }
        } catch { }
        return $fallback
    }
}

function Write-CleanStarLog {
    param([string]$LogDir, [ValidateSet('INFO','WARN','ERROR','ACTION','DEBUG')][string]$Level = 'INFO', [string]$Message)
    if ([string]::IsNullOrWhiteSpace($LogDir)) { return }
    try {
        if (-not (Test-Path -LiteralPath $LogDir -PathType Container)) {
            [void](New-Item -ItemType Directory -Path $LogDir -Force -ErrorAction Stop)
        }
        $file = Join-Path $LogDir ('vram-cleanstar_{0:yyyy-MM-dd}.log' -f (Get-Date))
        $line = '{0:yyyy-MM-dd HH:mm:ss.fff} [{1}] {2}{3}' -f (Get-Date), $Level, $Message, [Environment]::NewLine
        [IO.File]::AppendAllText($file, $line, (New-Object System.Text.UTF8Encoding($false)))
    } catch { }
}

# -----------------------------------------------------------------------------
# Interop: DXGI-Adapteraufzaehlung + Vordergrundfenster (C# 5 / Add-Type)
# -----------------------------------------------------------------------------
function Initialize-CleanStarInterop {
    if ($script:InteropAvailable -eq $true -and ('VramCleanStar.Interop.Dxgi' -as [type])) { return $true }
    try {
        if (-not ('VramCleanStar.Interop.Dxgi' -as [type])) {
            $code = @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

namespace VramCleanStar.Interop
{
    [StructLayout(LayoutKind.Sequential)]
    public struct LUID { public uint LowPart; public int HighPart; }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct DXGI_ADAPTER_DESC1
    {
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)]
        public string Description;
        public uint VendorId;
        public uint DeviceId;
        public uint SubSysId;
        public uint Revision;
        public UIntPtr DedicatedVideoMemory;
        public UIntPtr DedicatedSystemMemory;
        public UIntPtr SharedSystemMemory;
        public LUID AdapterLuid;
        public uint Flags;
    }

    public class AdapterRecord
    {
        public int Index;
        public string Description;
        public uint VendorId;
        public uint DeviceId;
        public ulong DedicatedVideoMemory;
        public ulong DedicatedSystemMemory;
        public ulong SharedSystemMemory;
        public uint LuidLow;
        public int LuidHigh;
        public uint Flags;
    }

    [ComImport, Guid("29038f61-3839-4626-91fd-086879011a05"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IDXGIAdapter1
    {
        void SetPrivateData();
        void SetPrivateDataInterface();
        void GetPrivateData();
        void GetParent();
        void EnumOutputs();
        void GetDesc();
        void CheckInterfaceSupport();
        [PreserveSig] int GetDesc1(out DXGI_ADAPTER_DESC1 pDesc);
    }

    [ComImport, Guid("770aae78-f26f-4dba-a829-253c83d1b387"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IDXGIFactory1
    {
        void SetPrivateData();
        void SetPrivateDataInterface();
        void GetPrivateData();
        void GetParent();
        void EnumAdapters();
        void MakeWindowAssociation();
        void GetWindowAssociation();
        void CreateSwapChain();
        void CreateSoftwareAdapter();
        [PreserveSig] int EnumAdapters1(uint Adapter, [MarshalAs(UnmanagedType.Interface)] out IDXGIAdapter1 ppAdapter);
        [PreserveSig] int IsCurrent();
    }

    public static class Dxgi
    {
        [DllImport("dxgi.dll", ExactSpelling = true, PreserveSig = true)]
        private static extern int CreateDXGIFactory1(ref Guid riid, [MarshalAs(UnmanagedType.Interface)] out IDXGIFactory1 ppFactory);

        public static AdapterRecord[] EnumerateAdapters()
        {
            List<AdapterRecord> list = new List<AdapterRecord>();
            Guid iid = new Guid("770aae78-f26f-4dba-a829-253c83d1b387");
            IDXGIFactory1 factory = null;
            int hr = CreateDXGIFactory1(ref iid, out factory);
            if (hr != 0 || factory == null) throw new InvalidOperationException("CreateDXGIFactory1 failed: 0x" + hr.ToString("X8"));
            try
            {
                for (uint i = 0; i < 32; i++)
                {
                    IDXGIAdapter1 adapter = null;
                    int ehr = factory.EnumAdapters1(i, out adapter);
                    if (ehr != 0 || adapter == null) break;
                    try
                    {
                        DXGI_ADAPTER_DESC1 desc;
                        if (adapter.GetDesc1(out desc) == 0)
                        {
                            AdapterRecord rec = new AdapterRecord();
                            rec.Index = (int)i;
                            rec.Description = desc.Description == null ? "" : desc.Description;
                            rec.VendorId = desc.VendorId;
                            rec.DeviceId = desc.DeviceId;
                            rec.DedicatedVideoMemory = unchecked((ulong)desc.DedicatedVideoMemory.ToUInt64());
                            rec.DedicatedSystemMemory = unchecked((ulong)desc.DedicatedSystemMemory.ToUInt64());
                            rec.SharedSystemMemory = unchecked((ulong)desc.SharedSystemMemory.ToUInt64());
                            rec.LuidLow = desc.AdapterLuid.LowPart;
                            rec.LuidHigh = desc.AdapterLuid.HighPart;
                            rec.Flags = desc.Flags;
                            list.Add(rec);
                        }
                    }
                    finally { Marshal.ReleaseComObject(adapter); }
                }
            }
            finally { Marshal.ReleaseComObject(factory); }
            return list.ToArray();
        }
    }

    public static class NativeWindow
    {
        [StructLayout(LayoutKind.Sequential)]
        public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }

        [DllImport("user32.dll")] private static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);
        [DllImport("user32.dll")] private static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);
        [DllImport("user32.dll")] private static extern bool IsWindowVisible(IntPtr hWnd);
        [DllImport("user32.dll")] private static extern int GetSystemMetrics(int nIndex);

        public static int[] GetForegroundInfo()
        {
            IntPtr h = GetForegroundWindow();
            uint pid = 0;
            RECT r = new RECT();
            bool ok = false;
            bool vis = false;
            if (h != IntPtr.Zero)
            {
                GetWindowThreadProcessId(h, out pid);
                ok = GetWindowRect(h, out r);
                vis = IsWindowVisible(h);
            }
            return new int[] {
                unchecked((int)pid),
                ok ? r.Left : 0, ok ? r.Top : 0, ok ? r.Right : 0, ok ? r.Bottom : 0,
                GetSystemMetrics(0), GetSystemMetrics(1), vis ? 1 : 0
            };
        }
    }
}
'@
            Add-Type -TypeDefinition $code -Language CSharp -ErrorAction Stop
        }
        $script:InteropAvailable = $true
        return $true
    } catch {
        $script:InteropAvailable = $false
        $script:InteropError = $_.Exception.Message
        return $false
    }
}

function Get-CleanStarForegroundWindow {
    if (-not (Initialize-CleanStarInterop)) { return $null }
    try {
        $info = [VramCleanStar.Interop.NativeWindow]::GetForegroundInfo()
        if ($null -eq $info -or $info.Length -lt 8) { return $null }
        $w = [int]$info[5]; $h = [int]$info[6]
        $vis = ([int]$info[7] -ne 0)
        $left = [int]$info[1]; $top = [int]$info[2]; $right = [int]$info[3]; $bottom = [int]$info[4]
        $full = ($vis -and $w -gt 0 -and $h -gt 0 -and $left -le 0 -and $top -le 0 -and $right -ge $w -and $bottom -ge $h)
        return @{ Pid = [int]$info[0]; Left = $left; Top = $top; Right = $right; Bottom = $bottom; ScreenWidth = $w; ScreenHeight = $h; Visible = $vis; IsFullscreen = $full }
    } catch {
        return $null
    }
}

function Get-CleanStarDxgiAdapters {
    if (-not (Initialize-CleanStarInterop)) { return @() }
    try { return @([VramCleanStar.Interop.Dxgi]::EnumerateAdapters()) } catch { return @() }
}

function Get-CleanStarRegistryGpuEntries {
    $list = New-Object System.Collections.ArrayList
    $classKey = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
    try {
        $subs = @(Get-ChildItem -LiteralPath $classKey -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^\d{4}$' })
    } catch { return @() }
    foreach ($sub in $subs) {
        try {
            $p = Get-ItemProperty -LiteralPath $sub.PSPath -ErrorAction Stop
            $desc = [string]$p.DriverDesc
            if ([string]::IsNullOrWhiteSpace($desc)) { continue }
            $qw = $null
            try {
                if ($p.PSObject.Properties.Name -contains 'HardwareInformation.qwMemorySize') {
                    $qw = [int64]$p.'HardwareInformation.qwMemorySize'
                }
            } catch { $qw = $null }
            $provider = $null; try { $provider = [string]$p.ProviderName } catch { }
            $drvVer = $null; try { $drvVer = [string]$p.DriverVersion } catch { }
            $matchId = $null; try { $matchId = [string]$p.MatchingDeviceId } catch { }
            [void]$list.Add(@{
                Key = [string]$sub.PSChildName; DriverDesc = $desc; ProviderName = $provider; DriverVersion = $drvVer;
                MatchingDeviceId = $matchId; RegistryTotalBytes = $qw
            })
        } catch { }
    }
    return @($list.ToArray())
}

function Get-CleanStarVendorFromIds {
    param([uint32]$VendorId = 0, [string]$Name = '')
    if ($VendorId -eq 0x1002) { return 'AMD' }
    if ($VendorId -eq 0x10DE) { return 'NVIDIA' }
    if ($VendorId -eq 0x8086) { return 'Intel' }
    if ($VendorId -eq 0x1414) { return 'Microsoft' }
    if (-not [string]::IsNullOrWhiteSpace($Name)) {
        if ($Name -match 'AMD|Radeon|ATI ') { return 'AMD' }
        if ($Name -match 'NVIDIA|GeForce|RTX|GTX|Quadro|Tesla') { return 'NVIDIA' }
        if ($Name -match 'Intel|Arc|Iris|UHD Graphics') { return 'Intel' }
        if ($Name -match 'Microsoft|Basic Render') { return 'Microsoft' }
    }
    return 'Unbekannt'
}

function Get-CleanStarHagsStatus {
    $res = @{ Available = $false; Enabled = $null; RawValue = $null; Note = 'HAGS-Status nicht ermittelbar.' }
    try {
        $p = Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -ErrorAction Stop
        if ($p.PSObject.Properties.Name -contains 'HwSchMode') {
            $v = [int]$p.HwSchMode
            $res.Available = $true
            $res.RawValue = $v
            if ($v -eq 2) { $res.Enabled = $true; $res.Note = 'Hardwarebeschleunigte GPU-Planung (HAGS) ist aktiv.' }
            elseif ($v -eq 1) { $res.Enabled = $false; $res.Note = 'Hardwarebeschleunigte GPU-Planung (HAGS) ist deaktiviert.' }
            else { $res.Note = "HAGS-Registerwert: $v" }
        }
    } catch {
        $res.Note = "HAGS-Status nicht lesbar: $($_.Exception.Message)"
    }
    return $res
}

function Get-CleanStarAdapterInfo {
    param([switch]$Refresh)
    if (-not $Refresh -and $null -ne $script:AdapterInfoCache) { return $script:AdapterInfoCache }

    $result = @{ Adapters = @(); Source = 'Keine'; InteropAvailable = $false; Error = $null; Hags = $null; RegistryEntries = @() }
    $interopOk = Initialize-CleanStarInterop
    $result.InteropAvailable = $interopOk
    $dxgi = @()
    if ($interopOk) {
        try { $dxgi = @([VramCleanStar.Interop.Dxgi]::EnumerateAdapters()) }
        catch { $result.Error = $_.Exception.Message }
    }
    $cim = @()
    try { $cim = @(Get-CimInstance -ClassName Win32_VideoController -ErrorAction Stop) }
    catch { if (-not $result.Error) { $result.Error = $_.Exception.Message } }
    $reg = @(Get-CleanStarRegistryGpuEntries)
    $result.RegistryEntries = $reg
    $adapters = New-Object System.Collections.ArrayList

    if ($dxgi.Count -gt 0) {
        $result.Source = 'DXGI'
        foreach ($r in $dxgi) {
            $vendor = Get-CleanStarVendorFromIds -VendorId ([uint32]$r.VendorId) -Name ([string]$r.Description)
            $luidKey = ('0x{0:x8}_0x{1:x8}' -f ([uint32]$r.LuidHigh), [uint32]$r.LuidLow)
            $isSoftware = (((([uint32]$r.Flags) -band 2) -ne 0) -or ($vendor -eq 'Microsoft'))
            $regMatch = $null
            foreach ($e in $reg) { if ($e.DriverDesc -ieq [string]$r.Description) { $regMatch = $e; break } }
            if ($null -eq $regMatch) {
                $idPattern = ('VEN_{0:X4}&DEV_{1:X4}' -f ([uint32]$r.VendorId), [uint32]$r.DeviceId)
                foreach ($e in $reg) { if ($e.MatchingDeviceId -and ($e.MatchingDeviceId -match $idPattern)) { $regMatch = $e; break } }
            }
            $cimMatch = $null
            foreach ($c in $cim) { if ([string]$c.Name -ieq [string]$r.Description) { $cimMatch = $c; break } }
            if ($null -eq $cimMatch -and $null -ne $regMatch -and $regMatch.MatchingDeviceId) {
                foreach ($c in $cim) { if ([string]$c.PNPDeviceID -ieq $regMatch.MatchingDeviceId) { $cimMatch = $c; break } }
            }
            $driverDate = $null
            if ($null -ne $cimMatch) { try { $driverDate = ([datetime]$cimMatch.DriverDate).ToString('yyyy-MM-dd') } catch { } }
            $driverVersion = $null
            if ($null -ne $regMatch -and -not [string]::IsNullOrWhiteSpace($regMatch.DriverVersion)) { $driverVersion = $regMatch.DriverVersion }
            elseif ($null -ne $cimMatch) { $driverVersion = [string]$cimMatch.DriverVersion }
            $regTotal = [int64]0
            if ($null -ne $regMatch -and $null -ne $regMatch.RegistryTotalBytes) { $regTotal = [int64]$regMatch.RegistryTotalBytes }
            [void]$adapters.Add(@{
                Index = [int]$r.Index; Name = [string]$r.Description; Vendor = $vendor;
                VendorId = [uint32]$r.VendorId; DeviceId = [uint32]$r.DeviceId;
                LuidKey = $luidKey; LuidLow = [uint32]$r.LuidLow; LuidHigh = [uint32]$r.LuidHigh;
                DedicatedTotalBytes = [int64]$r.DedicatedVideoMemory; SharedTotalBytes = [int64]$r.SharedSystemMemory;
                RegistryTotalBytes = $regTotal; IsSoftware = [bool]$isSoftware;
                DriverVersion = $driverVersion; DriverDate = $driverDate;
                PnpDeviceId = if ($null -ne $cimMatch -and $cimMatch.PNPDeviceID) { [string]$cimMatch.PNPDeviceID } elseif ($null -ne $regMatch) { [string]$regMatch.MatchingDeviceId } else { $null };
                Status = if ($null -ne $cimMatch) { [string]$cimMatch.Status } else { $null }
            })
        }
    } elseif ($cim.Count -gt 0) {
        $result.Source = 'CIM'
        $idx = 0
        foreach ($c in $cim) {
            $vendor = Get-CleanStarVendorFromIds -VendorId 0 -Name ([string]$c.Name)
            $regMatch = $null
            foreach ($e in $reg) { if ($e.DriverDesc -ieq [string]$c.Name) { $regMatch = $e; break } }
            $total = [int64]0
            if ($null -ne $regMatch -and $null -ne $regMatch.RegistryTotalBytes) { $total = [int64]$regMatch.RegistryTotalBytes }
            elseif ($null -ne $c.AdapterRAM) { $total = [int64]$c.AdapterRAM }
            $driverDate = $null; try { $driverDate = ([datetime]$c.DriverDate).ToString('yyyy-MM-dd') } catch { }
            $regTotal = [int64]0
            if ($null -ne $regMatch -and $null -ne $regMatch.RegistryTotalBytes) { $regTotal = [int64]$regMatch.RegistryTotalBytes }
            [void]$adapters.Add(@{
                Index = $idx; Name = [string]$c.Name; Vendor = $vendor; VendorId = 0; DeviceId = 0;
                LuidKey = ''; LuidLow = 0; LuidHigh = 0;
                DedicatedTotalBytes = $total; SharedTotalBytes = [int64]0;
                RegistryTotalBytes = $regTotal; IsSoftware = ($vendor -eq 'Microsoft');
                DriverVersion = [string]$c.DriverVersion; DriverDate = $driverDate;
                PnpDeviceId = [string]$c.PNPDeviceID; Status = [string]$c.Status
            })
            $idx++
        }
    }

    $result.Adapters = @($adapters.ToArray())
    $result.Hags = Get-CleanStarHagsStatus
    $script:AdapterInfoCache = $result
    return $result
}

# -----------------------------------------------------------------------------
# Instanznamen parsen
# -----------------------------------------------------------------------------
function ConvertFrom-CleanStarProcessInstance {
    param([string]$InstanceName)
    if ([string]::IsNullOrWhiteSpace($InstanceName)) { return $null }
    $m = [regex]::Match($InstanceName.Trim(), '^pid_(\d+)_luid_(0x[0-9a-fA-F]+_0x[0-9a-fA-F]+)_phys_(\d+)$', [Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if (-not $m.Success) { return $null }
    return @{ Pid = [int]$m.Groups[1].Value; LuidKey = $m.Groups[2].Value.ToLowerInvariant(); Phys = [int]$m.Groups[3].Value }
}

function ConvertFrom-CleanStarEngineInstance {
    param([string]$InstanceName)
    if ([string]::IsNullOrWhiteSpace($InstanceName)) { return $null }
    $m = [regex]::Match($InstanceName.Trim(), '^pid_(\d+)_luid_(0x[0-9a-fA-F]+_0x[0-9a-fA-F]+)_phys_(\d+)_eng_(\d+)_engtype_(.+)$', [Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if (-not $m.Success) { return $null }
    return @{ Pid = [int]$m.Groups[1].Value; LuidKey = $m.Groups[2].Value.ToLowerInvariant(); Phys = [int]$m.Groups[3].Value; EngineId = [int]$m.Groups[4].Value; EngineType = $m.Groups[5].Value.Trim() }
}

function ConvertFrom-CleanStarAdapterInstance {
    param([string]$InstanceName)
    if ([string]::IsNullOrWhiteSpace($InstanceName)) { return $null }
    $m = [regex]::Match($InstanceName.Trim(), '^luid_(0x[0-9a-fA-F]+_0x[0-9a-fA-F]+)_phys_(\d+)$', [Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if (-not $m.Success) { return $null }
    return @{ LuidKey = $m.Groups[1].Value.ToLowerInvariant(); Phys = [int]$m.Groups[2].Value }
}

# -----------------------------------------------------------------------------
# Datenquellen: WMI-Performanceklassen (primaer) und Get-Counter (Fallback)
# -----------------------------------------------------------------------------
function Get-CleanStarWmiSnapshotData {
    $res = @{ Success = $false; ProcessOk = $false; AdapterOk = $false; EngineOk = $false; Errors = @(); Processes = @(); Adapters = @(); Engines = @() }
    $errors = New-Object System.Collections.ArrayList

    try {
        $rows = @(Get-CimInstance -ClassName Win32_PerfFormattedData_GPUPerformanceCounters_GPUProcessMemory -ErrorAction Stop)
        $procs = New-Object System.Collections.ArrayList
        foreach ($r in $rows) {
            $inst = ConvertFrom-CleanStarProcessInstance -InstanceName ([string]$r.Name)
            if ($null -eq $inst) { continue }
            [void]$procs.Add(@{
                Pid = $inst.Pid; LuidKey = $inst.LuidKey; Phys = $inst.Phys;
                DedicatedBytes = [int64]$r.DedicatedUsage; SharedBytes = [int64]$r.SharedUsage;
                LocalBytes = [int64]$r.LocalUsage; NonLocalBytes = [int64]$r.NonLocalUsage;
                CommittedBytes = [int64]$r.TotalCommitted
            })
        }
        $res.Processes = @($procs.ToArray()); $res.ProcessOk = $true
    } catch { [void]$errors.Add("WMI GPUProcessMemory: $($_.Exception.Message)") }

    try {
        $rows = @(Get-CimInstance -ClassName Win32_PerfFormattedData_GPUPerformanceCounters_GPUAdapterMemory -ErrorAction Stop)
        $ads = New-Object System.Collections.ArrayList
        foreach ($r in $rows) {
            $inst = ConvertFrom-CleanStarAdapterInstance -InstanceName ([string]$r.Name)
            if ($null -eq $inst) { continue }
            [void]$ads.Add(@{ LuidKey = $inst.LuidKey; Phys = $inst.Phys; DedicatedBytes = [int64]$r.DedicatedUsage; SharedBytes = [int64]$r.SharedUsage; CommittedBytes = [int64]$r.TotalCommitted })
        }
        $res.Adapters = @($ads.ToArray()); $res.AdapterOk = $true
    } catch { [void]$errors.Add("WMI GPUAdapterMemory: $($_.Exception.Message)") }

    try {
        $rows = @(Get-CimInstance -ClassName Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine -ErrorAction Stop)
        $engs = New-Object System.Collections.ArrayList
        foreach ($r in $rows) {
            $inst = ConvertFrom-CleanStarEngineInstance -InstanceName ([string]$r.Name)
            if ($null -eq $inst) { continue }
            [void]$engs.Add(@{
                Pid = $inst.Pid; LuidKey = $inst.LuidKey; Phys = $inst.Phys; EngineId = $inst.EngineId; EngineType = $inst.EngineType;
                UtilizationPct = [double]$r.UtilizationPercentage; RunningTime = [int64]$r.RunningTime
            })
        }
        $res.Engines = @($engs.ToArray()); $res.EngineOk = $true
    } catch { [void]$errors.Add("WMI GPUEngine: $($_.Exception.Message)") }

    $res.Errors = @($errors.ToArray())
    $res.Success = ($res.ProcessOk -or $res.AdapterOk)
    return $res
}

function Get-CleanStarCounterSnapshotData {
    $res = @{ Success = $false; ProcessOk = $false; AdapterOk = $false; EngineOk = $false; Errors = @(); Processes = @(); Adapters = @(); Engines = @() }
    $errors = New-Object System.Collections.ArrayList
    $procMap = @{}
    $adapterMap = @{}
    $engs = New-Object System.Collections.ArrayList

    try {
        $paths = @(
            '\GPU Process Memory(*)\Dedicated Usage',
            '\GPU Process Memory(*)\Shared Usage',
            '\GPU Adapter Memory(*)\Dedicated Usage',
            '\GPU Adapter Memory(*)\Shared Usage'
        )
        $data = @(Get-Counter -Counter $paths -MaxSamples 1 -ErrorAction Stop)
        $samples = @($data[-1].CounterSamples)
        foreach ($s in $samples) {
            $path = ([string]$s.Path).ToLowerInvariant()
            $inst = [string]$s.InstanceName
            $val = [int64][math]::Round([double]$s.CookedValue)
            if ($path -match 'gpu process memory\(') {
                $pi = ConvertFrom-CleanStarProcessInstance -InstanceName $inst
                if ($null -eq $pi) { continue }
                $key = '{0}|{1}|{2}' -f $pi.Pid, $pi.LuidKey, $pi.Phys
                if (-not $procMap.ContainsKey($key)) { $procMap[$key] = @{ Pid = $pi.Pid; LuidKey = $pi.LuidKey; Phys = $pi.Phys; DedicatedBytes = [int64]0; SharedBytes = [int64]0; LocalBytes = [int64]0; NonLocalBytes = [int64]0; CommittedBytes = [int64]0 } }
                if ($path.EndsWith('dedicated usage')) { $procMap[$key].DedicatedBytes = $val }
                elseif ($path.EndsWith('shared usage')) { $procMap[$key].SharedBytes = $val }
            } elseif ($path -match 'gpu adapter memory\(') {
                $ai = ConvertFrom-CleanStarAdapterInstance -InstanceName $inst
                if ($null -eq $ai) { continue }
                $key = '{0}|{1}' -f $ai.LuidKey, $ai.Phys
                if (-not $adapterMap.ContainsKey($key)) { $adapterMap[$key] = @{ LuidKey = $ai.LuidKey; Phys = $ai.Phys; DedicatedBytes = [int64]0; SharedBytes = [int64]0; CommittedBytes = [int64]0 } }
                if ($path.EndsWith('dedicated usage')) { $adapterMap[$key].DedicatedBytes = $val }
                elseif ($path.EndsWith('shared usage')) { $adapterMap[$key].SharedBytes = $val }
            }
        }
        foreach ($k in @($procMap.Keys)) { $procMap[$k].CommittedBytes = $procMap[$k].DedicatedBytes + $procMap[$k].SharedBytes }
        foreach ($k in @($adapterMap.Keys)) { $adapterMap[$k].CommittedBytes = $adapterMap[$k].DedicatedBytes + $adapterMap[$k].SharedBytes }
        $res.Processes = @($procMap.Values); $res.Adapters = @($adapterMap.Values)
        $res.ProcessOk = $true; $res.AdapterOk = $true
    } catch { [void]$errors.Add("Get-Counter Speicher: $($_.Exception.Message)") }

    try {
        $data = @(Get-Counter -Counter '\GPU Engine(*)\Utilization Percentage' -MaxSamples 1 -ErrorAction Stop)
        $samples = @($data[-1].CounterSamples)
        foreach ($s in $samples) {
            $ei = ConvertFrom-CleanStarEngineInstance -InstanceName ([string]$s.InstanceName)
            if ($null -eq $ei) { continue }
            [void]$engs.Add(@{ Pid = $ei.Pid; LuidKey = $ei.LuidKey; Phys = $ei.Phys; EngineId = $ei.EngineId; EngineType = $ei.EngineType; UtilizationPct = [double]$s.CookedValue; RunningTime = [int64]0 })
        }
        $res.Engines = @($engs.ToArray()); $res.EngineOk = $true
    } catch { [void]$errors.Add("Get-Counter GPU Engine: $($_.Exception.Message)") }

    $res.Errors = @($errors.ToArray())
    $res.Success = ($res.ProcessOk -or $res.AdapterOk)
    return $res
}

# -----------------------------------------------------------------------------
# Snapshot: Adapter, Prozess-, Adapter- und Engine-Daten zusammenfuehren
# -----------------------------------------------------------------------------
function Get-CleanStarSnapshot {
    param(
        $Config = $null,
        [ValidateSet('Auto','WMI','Counter')][string]$DataSource = 'Auto',
        $AdaptersInfo = $null
    )
    $ts = Get-Date
    if ($null -eq $AdaptersInfo) { $AdaptersInfo = Get-CleanStarAdapterInfo }
    $errors = New-Object System.Collections.ArrayList
    $wmi = $null; $cnt = $null

    if ($DataSource -eq 'WMI' -or $DataSource -eq 'Auto') {
        $wmi = Get-CleanStarWmiSnapshotData
        foreach ($e in @($wmi.Errors)) { [void]$errors.Add($e) }
    }
    $needCounter = $false
    if ($DataSource -eq 'Counter') { $needCounter = $true }
    elseif ($DataSource -eq 'Auto') {
        if ($null -eq $wmi -or -not $wmi.ProcessOk -or -not $wmi.AdapterOk) { $needCounter = $true }
    }
    if ($needCounter) {
        $cnt = Get-CleanStarCounterSnapshotData
        foreach ($e in @($cnt.Errors)) { [void]$errors.Add($e) }
    }

    $procSource = $null; $adpSource = $null; $engSource = $null
    if ($DataSource -ne 'Counter' -and $null -ne $wmi -and $wmi.ProcessOk) { $procRows = @($wmi.Processes); $procSource = 'WMI' }
    elseif ($null -ne $cnt -and $cnt.ProcessOk) { $procRows = @($cnt.Processes); $procSource = 'Get-Counter' }
    else { $procRows = @() }

    if ($DataSource -ne 'Counter' -and $null -ne $wmi -and $wmi.AdapterOk) { $adpRows = @($wmi.Adapters); $adpSource = 'WMI' }
    elseif ($null -ne $cnt -and $cnt.AdapterOk) { $adpRows = @($cnt.Adapters); $adpSource = 'Get-Counter' }
    else { $adpRows = @() }

    if ($DataSource -ne 'Counter' -and $null -ne $wmi -and $wmi.EngineOk) { $engRows = @($wmi.Engines); $engSource = 'WMI' }
    elseif ($null -ne $cnt -and $cnt.EngineOk) { $engRows = @($cnt.Engines); $engSource = 'Get-Counter' }
    else { $engRows = @() }

    $srcList = @()
    foreach ($s in @($procSource, $adpSource, $engSource)) { if ($s -and ($srcList -notcontains $s)) { $srcList += $s } }
    $sourceLabel = if ($srcList.Count -gt 0) { $srcList -join '+' } else { 'Keine' }

    # Prozesse aggregieren (Dedupe je PID+LUID+Phys)
    $procByPid = @{}
    $procLuidTotals = @{}
    $seenProc = @{}
    foreach ($r in $procRows) {
        $pidNum = [int]$r.Pid
        if ($pidNum -le 0) { continue }
        $lk = ([string]$r.LuidKey).ToLowerInvariant()
        $instKey = '{0}|{1}|{2}' -f $pidNum, $lk, $r.Phys
        if ($seenProc.ContainsKey($instKey)) { continue }
        $seenProc[$instKey] = $true
        if (-not $procByPid.ContainsKey($pidNum)) {
            $procByPid[$pidNum] = @{
                Pid = $pidNum; DedicatedBytes = [int64]0; SharedBytes = [int64]0; LocalBytes = [int64]0; NonLocalBytes = [int64]0;
                CommittedBytes = [int64]0; EngineUtilPct = [double]0; Engines = @(); EngineContexts = 0; Adapters = @{}
            }
        }
        $p = $procByPid[$pidNum]
        $p.DedicatedBytes += [int64]$r.DedicatedBytes
        $p.SharedBytes += [int64]$r.SharedBytes
        $p.LocalBytes += [int64]$r.LocalBytes
        $p.NonLocalBytes += [int64]$r.NonLocalBytes
        $p.CommittedBytes += [int64]$r.CommittedBytes
        if (-not $p.Adapters.ContainsKey($lk)) { $p.Adapters[$lk] = @{ DedicatedBytes = [int64]0; SharedBytes = [int64]0 } }
        $p.Adapters[$lk].DedicatedBytes += [int64]$r.DedicatedBytes
        $p.Adapters[$lk].SharedBytes += [int64]$r.SharedBytes
        if (-not $procLuidTotals.ContainsKey($lk)) { $procLuidTotals[$lk] = @{ DedicatedBytes = [int64]0; SharedBytes = [int64]0 } }
        $procLuidTotals[$lk].DedicatedBytes += [int64]$r.DedicatedBytes
        $procLuidTotals[$lk].SharedBytes += [int64]$r.SharedBytes
    }

    # Adapter-Speicher aggregieren (Dedupe je LUID+Phys)
    $adpByLuid = @{}
    $seenAdp = @{}
    foreach ($r in $adpRows) {
        $lk = ([string]$r.LuidKey).ToLowerInvariant()
        if ([string]::IsNullOrWhiteSpace($lk)) { continue }
        $instKey = '{0}|{1}' -f $lk, $r.Phys
        if ($seenAdp.ContainsKey($instKey)) { continue }
        $seenAdp[$instKey] = $true
        if (-not $adpByLuid.ContainsKey($lk)) { $adpByLuid[$lk] = @{ LuidKey = $lk; DedicatedBytes = [int64]0; SharedBytes = [int64]0; CommittedBytes = [int64]0 } }
        $adpByLuid[$lk].DedicatedBytes += [int64]$r.DedicatedBytes
        $adpByLuid[$lk].SharedBytes += [int64]$r.SharedBytes
        $adpByLuid[$lk].CommittedBytes += [int64]$r.CommittedBytes
    }

    # Engine-Daten (Dedupe je PID+LUID+Phys+EngineId)
    $engineSeen = @{}
    $engineByAdapter = @{}
    foreach ($r in $engRows) {
        $pk = [int]$r.Pid
        $lk = ([string]$r.LuidKey).ToLowerInvariant()
        $instKey = '{0}|{1}|{2}|{3}' -f $pk, $lk, $r.Phys, $r.EngineId
        if ($engineSeen.ContainsKey($instKey)) { continue }
        $engineSeen[$instKey] = $true
        $util = [double]$r.UtilizationPct
        if ($util -lt 0) { $util = 0 }
        if (-not $engineByAdapter.ContainsKey($lk)) { $engineByAdapter[$lk] = @{ UtilSum = [double]0 } }
        $engineByAdapter[$lk].UtilSum += $util
        if ($pk -gt 0 -and $procByPid.ContainsKey($pk)) {
            $p = $procByPid[$pk]
            $p.EngineUtilPct += $util
            $p.EngineContexts += 1
            if ($util -gt 0.0001) {
                $label = ([string]$r.EngineType).Trim()
                if ($label -and ($p.Engines -notcontains $label)) { $p.Engines += $label }
            }
        }
    }
    foreach ($k in @($procByPid.Keys)) { if ($procByPid[$k].EngineUtilPct -gt 100) { $procByPid[$k].EngineUtilPct = [double]100 } }
    foreach ($k in @($engineByAdapter.Keys)) { if ($engineByAdapter[$k].UtilSum -gt 100) { $engineByAdapter[$k].UtilSum = [double]100 } }

    # Adapter zusammenfuehren
    $adapters = New-Object System.Collections.ArrayList
    $knownLuids = @{}
    foreach ($a in @($AdaptersInfo.Adapters)) {
        $lk = ([string]$a.LuidKey).ToLowerInvariant()
        if ($lk) { $knownLuids[$lk] = $true }
        $dedUsed = [int64]0; $shrUsed = [int64]0
        if ($lk -and $adpByLuid.ContainsKey($lk)) { $dedUsed = $adpByLuid[$lk].DedicatedBytes; $shrUsed = $adpByLuid[$lk].SharedBytes }
        elseif ($lk -and $procLuidTotals.ContainsKey($lk)) { $dedUsed = $procLuidTotals[$lk].DedicatedBytes; $shrUsed = $procLuidTotals[$lk].SharedBytes }
        $free = $null
        if ([int64]$a.DedicatedTotalBytes -gt 0) {
            $f = [int64]$a.DedicatedTotalBytes - $dedUsed
            if ($f -lt 0) { $f = 0 }
            $free = [int64]$f
        }
        [void]$adapters.Add(@{
            Index = $a.Index; Name = $a.Name; Vendor = $a.Vendor; VendorId = $a.VendorId; DeviceId = $a.DeviceId;
            LuidKey = $a.LuidKey; DedicatedTotalBytes = [int64]$a.DedicatedTotalBytes; SharedTotalBytes = [int64]$a.SharedTotalBytes;
            RegistryTotalBytes = [int64]$a.RegistryTotalBytes; IsSoftware = [bool]$a.IsSoftware;
            DriverVersion = $a.DriverVersion; DriverDate = $a.DriverDate; PnpDeviceId = $a.PnpDeviceId; Status = $a.Status;
            DedicatedUsedBytes = $dedUsed; SharedUsedBytes = $shrUsed; DedicatedFreeBytes = $free;
            EngineUtilPct = if ($lk -and $engineByAdapter.ContainsKey($lk)) { [double]$engineByAdapter[$lk].UtilSum } else { [double]0 }
        })
    }
    foreach ($lk in @($adpByLuid.Keys)) {
        if ($knownLuids.ContainsKey($lk)) { continue }
        [void]$adapters.Add(@{
            Index = -1; Name = "Grafikadapter (LUID $lk)"; Vendor = 'Unbekannt'; VendorId = 0; DeviceId = 0; LuidKey = $lk;
            DedicatedTotalBytes = [int64]0; SharedTotalBytes = [int64]0; RegistryTotalBytes = [int64]0; IsSoftware = $false;
            DriverVersion = $null; DriverDate = $null; PnpDeviceId = $null; Status = $null;
            DedicatedUsedBytes = $adpByLuid[$lk].DedicatedBytes; SharedUsedBytes = $adpByLuid[$lk].SharedBytes;
            DedicatedFreeBytes = $null; EngineUtilPct = if ($engineByAdapter.ContainsKey($lk)) { [double]$engineByAdapter[$lk].UtilSum } else { [double]0 }
        })
    }

    $adapterArr = @($adapters.ToArray())
    $hw = @($adapterArr | Where-Object { -not $_.IsSoftware })
    if ($hw.Count -eq 0) { $hw = @($adapterArr) }
    $totalDed = [int64]0; $totalSharedLimit = [int64]0; $usedDed = [int64]0; $usedShared = [int64]0; $utilSum = [double]0
    foreach ($a in $hw) {
        $totalDed += [int64]$a.DedicatedTotalBytes
        $totalSharedLimit += [int64]$a.SharedTotalBytes
        $usedDed += [int64]$a.DedicatedUsedBytes
        $usedShared += [int64]$a.SharedUsedBytes
        $utilSum += [double]$a.EngineUtilPct
    }
    if ($utilSum -gt 100) { $utilSum = [double]100 }
    $freeDed = $totalDed - $usedDed
    if ($freeDed -lt 0) { $freeDed = 0 }
    $procDedSum = [int64]0; $procSharedSum = [int64]0
    foreach ($k in @($procByPid.Keys)) { $procDedSum += [int64]$procByPid[$k].DedicatedBytes; $procSharedSum += [int64]$procByPid[$k].SharedBytes }
    $overhead = $usedDed - $procDedSum
    if ($overhead -lt 0) { $overhead = 0 }

    $available = ($null -ne $procSource -or $null -ne $adpSource)
    $hags = $null
    if ($AdaptersInfo -is [System.Collections.IDictionary] -and $AdaptersInfo.ContainsKey('Hags')) { $hags = $AdaptersInfo.Hags }

    return @{
        Available = $available; Source = $sourceLabel; ProcessSource = $procSource; AdapterSource = $adpSource; EngineSource = $engSource;
        Timestamp = $ts; DataSourceRequested = $DataSource;
        Adapters = $adapterArr;
        Totals = @{
            TotalDedicatedBytes = $totalDed; TotalSharedLimitBytes = $totalSharedLimit;
            TotalDedicatedUsedBytes = $usedDed; TotalDedicatedFreeBytes = [int64]$freeDed;
            TotalSharedUsedBytes = $usedShared; EngineUtilPct = $utilSum;
            ProcessDedicatedSumBytes = $procDedSum; ProcessSharedSumBytes = $procSharedSum;
            ReservedOverheadBytes = [int64]$overhead
        };
        ProcessesByPid = $procByPid;
        EngineDataAvailable = ($null -ne $engSource);
        Errors = @($errors.ToArray());
        Hags = $hags
    }
}

# -----------------------------------------------------------------------------
# Spielerkennung
# -----------------------------------------------------------------------------
function Get-CleanStarGameSet {
    param($Config)
    $set = @{}
    foreach ($g in (Get-CleanStarBuiltInGameNames)) { $set[([string]$g).ToLowerInvariant()] = $true }
    if ($null -ne $Config -and $Config.ContainsKey('GameProcesses')) {
        foreach ($g in @($Config.GameProcesses)) {
            $n = ConvertTo-CleanStarProcessName -Name ([string]$g)
            if ($null -ne $n) { $set[$n] = $true }
        }
    }
    return $set
}

function Test-CleanStarGame {
    param(
        [string]$NameKey,
        [string]$Path = '',
        [bool]$IsForegroundFullscreen = $false,
        [int64]$DedicatedBytes = 0,
        [string]$WindowTitle = '',
        $Config = $null,
        $CatalogEntry = $null,
        [hashtable]$GameSet = $null
    )
    $nk = ([string]$NameKey).ToLowerInvariant()
    if ([string]::IsNullOrWhiteSpace($nk)) { return @{ IsGame = $false; Reason = '' } }
    if ($null -eq $GameSet) { $GameSet = Get-CleanStarGameSet -Config $Config }
    if ($GameSet.ContainsKey($nk)) { return @{ IsGame = $true; Reason = 'Bekannter Spiel-Prozessname' } }
    if ($nk -match '-(win64|win32)-shipping$' -or $nk -match '-win64-shipping-') { return @{ IsGame = $true; Reason = 'Unreal-/Shipping-Spielprozess' } }
    $isCatalogEligible = ($null -ne $CatalogEntry -and [bool]$CatalogEntry.Eligible)
    if (-not $isCatalogEligible -and -not [string]::IsNullOrWhiteSpace($Path)) {
        foreach ($rule in (Get-CleanStarGamePathRules)) {
            if ($Path -match [regex]::Escape([string]$rule.Pattern)) {
                $minBytes = [int64]$rule.RequireDedicatedMB * 1MB
                if ($DedicatedBytes -ge $minBytes) {
                    return @{ IsGame = $true; Reason = "Spielverzeichnis ($($rule.Pattern))" }
                }
            }
        }
    }
    if ($IsForegroundFullscreen -and $DedicatedBytes -ge (300MB) -and -not $isCatalogEligible) {
        return @{ IsGame = $true; Reason = 'Vollbild im Vordergrund mit hohem VRAM-Verbrauch' }
    }
    return @{ IsGame = $false; Reason = '' }
}

# -----------------------------------------------------------------------------
# Schutz-/Sicherheitskontext
# -----------------------------------------------------------------------------
function Get-CleanStarOwnProcessIds {
    $ids = @{}
    $ids[[int]$PID] = $true
    $cur = [int]$PID
    for ($i = 0; $i -lt 12; $i++) {
        try {
            $proc = Get-CimInstance -ClassName Win32_Process -Filter "ProcessId=$cur" -ErrorAction Stop
            if ($null -eq $proc) { break }
            $parent = [int]$proc.ParentProcessId
            if ($parent -le 0 -or $ids.ContainsKey($parent)) { break }
            $ids[$parent] = $true
            $cur = $parent
        } catch { break }
    }
    return $ids
}

function Get-CleanStarSafetyContext {
    param($Config)
    $catalogIndex = Get-CleanStarCatalogIndex
    $protectedSet = @{}
    foreach ($n in (Get-CleanStarBuiltInProtectedNames)) { $protectedSet[([string]$n).ToLowerInvariant()] = $true }
    if ($null -ne $Config -and $Config.ContainsKey('ProtectedApps')) {
        foreach ($n in @($Config.ProtectedApps)) { $protectedSet[([string]$n).ToLowerInvariant()] = $true }
    }
    $allowedSet = @{}
    if ($null -ne $Config -and $Config.ContainsKey('AllowedApps')) {
        foreach ($n in @($Config.AllowedApps)) { $allowedSet[([string]$n).ToLowerInvariant()] = $true }
    }
    $curSession = -1
    try { $curSession = [int](Get-Process -Id $PID).SessionId } catch { $curSession = -1 }
    return @{
        Config = $Config; CatalogIndex = $catalogIndex; ProtectedNameSet = $protectedSet; AllowedSet = $allowedSet;
        GameSet = (Get-CleanStarGameSet -Config $Config); ProtectedPatterns = @(Get-CleanStarProtectedPatterns);
        OwnIds = (Get-CleanStarOwnProcessIds); CurrentSessionId = $curSession
    }
}

# -----------------------------------------------------------------------------
# Klassifikation eines Prozesses (Schutz hat immer Vorrang)
# -----------------------------------------------------------------------------
function Get-CleanStarClassification {
    param(
        [string]$NameKey,
        [string]$Path = $null,
        [int]$SessionId = -1,
        [int]$CurrentSessionId = -1,
        [bool]$IsOwnProcess = $false,
        [bool]$IsGame = $false,
        [string]$GameReason = '',
        $Config = $null,
        $CatalogIndex = $null,
        [hashtable]$ProtectedNameSet = $null,
        [string[]]$ProtectedPatterns = $null,
        [hashtable]$AllowedSet = $null,
        $CatalogEntry = $null
    )
    $nk = ([string]$NameKey).ToLowerInvariant()
    if ($null -eq $CatalogIndex) { $CatalogIndex = Get-CleanStarCatalogIndex }
    if ($null -eq $ProtectedNameSet) {
        $ProtectedNameSet = @{}
        foreach ($n in (Get-CleanStarBuiltInProtectedNames)) { $ProtectedNameSet[([string]$n).ToLowerInvariant()] = $true }
        if ($null -ne $Config -and $Config.ContainsKey('ProtectedApps')) {
            foreach ($n in @($Config.ProtectedApps)) { $ProtectedNameSet[([string]$n).ToLowerInvariant()] = $true }
        }
    }
    if ($null -eq $AllowedSet) {
        $AllowedSet = @{}
        if ($null -ne $Config -and $Config.ContainsKey('AllowedApps')) {
            foreach ($n in @($Config.AllowedApps)) { $AllowedSet[([string]$n).ToLowerInvariant()] = $true }
        }
    }
    if ($null -eq $ProtectedPatterns) { $ProtectedPatterns = @(Get-CleanStarProtectedPatterns) }
    if ($null -eq $CatalogEntry -and $CatalogIndex.ContainsKey($nk)) { $CatalogEntry = $CatalogIndex[$nk] }

    $cat = $null
    if ($null -ne $CatalogEntry) { $cat = [string]$CatalogEntry.Category }
    $display = if ($null -ne $CatalogEntry) { [string]$CatalogEntry.Name } else { $nk }
    $note = if ($null -ne $CatalogEntry) { [string]$CatalogEntry.Note } else { '' }
    $risk = if ($null -ne $CatalogEntry) { [string]$CatalogEntry.Risk } else { 'High' }
    $safe = if ($null -ne $CatalogEntry) { [bool]$CatalogEntry.SafeProfile } else { $false }

    $mk = {
        param($category, $disp, $r, $sf, $eligible, $status, $label, $reason, $n, $game, $gameReason)
        return @{
            Category = $category; DisplayName = $disp; Risk = $r; SafeProfile = [bool]$sf; Eligible = [bool]$eligible;
            Status = $status; StatusLabel = $label; Reason = $reason; Note = $n; IsGame = [bool]$game; GameReason = $gameReason
        }
    }

    if ($IsOwnProcess) { return (& $mk 'System' $display 'Critical' $false $false 'own' 'GESCHUETZT (eigener Prozess)' 'Prozess des Optimierungstools bzw. seiner Startkette.' $note $false '') }
    if ($IsGame) { return (& $mk 'Game' $display 'Critical' $false $false 'game' 'SPIEL (GESCHUETZT)' $GameReason $note $true $GameReason) }
    if ($ProtectedNameSet.ContainsKey($nk)) {
        $c = if ($cat) { $cat } else { 'System' }
        return (& $mk $c $display 'Critical' $false $false 'protected' 'GESCHUETZT (System/Treiber)' 'Steht auf der Schutzliste (Windows/Treiber/Sicherheit oder benutzerdefiniert).' $note $false '')
    }
    foreach ($pat in $ProtectedPatterns) {
        if ($nk -match $pat) {
            $c = if ($cat) { $cat } else { 'System' }
            return (& $mk $c $display 'Critical' $false $false 'driver' 'GESCHUETZT (Treiber/System)' "Treiber-/Systemmuster: $pat" $note $false '')
        }
    }
    if ($null -ne $CatalogEntry -and -not [bool]$CatalogEntry.Eligible) {
        return (& $mk $cat $display 'Critical' $false $false 'vendor' 'GESCHUETZT (Hersteller/System)' 'Hersteller- oder Windows-Komponente - wird nie beendet.' $note $false '')
    }
    if ($CurrentSessionId -gt 0 -and $SessionId -gt 0 -and $SessionId -ne $CurrentSessionId) {
        $c = if ($cat) { $cat } else { 'Unbekannt' }
        return (& $mk $c $display 'High' $false $false 'otherSession' 'ANDERE SITZUNG (GESCHUETZT)' "Prozess laeuft in Sitzung $SessionId (aktuell $CurrentSessionId)." $note $false '')
    }
    if ([string]::IsNullOrWhiteSpace($Path)) {
        $c = if ($cat) { $cat } else { 'Unbekannt' }
        return (& $mk $c $display 'High' $false $false 'noPath' 'GESCHUETZT (Pfad nicht lesbar)' 'Prozesspfad nicht ermittelbar (z. B. erhoehte Rechte) - bleibt geschuetzt.' $note $false '')
    }
    $normPath = $Path
    try { $normPath = [IO.Path]::GetFullPath($Path) } catch { $normPath = $Path }
    $winDir = [string]$env:SystemRoot
    $isWinPath = $false
    if (-not [string]::IsNullOrWhiteSpace($winDir)) {
        $prefix = $winDir.TrimEnd('\') + '\'
        if ($normPath.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) { $isWinPath = $true }
    }
    if ($normPath -match '\\WindowsApps\\' -or $normPath -match '\\SystemApps\\') { $isWinPath = $true }
    if ($isWinPath) {
        $c = if ($cat) { $cat } else { 'SystemComponent' }
        return (& $mk $c $display 'Critical' $false $false 'windowsPath' 'GESCHUETZT (Windows-Komponente)' 'Pfad liegt im Windows-Verzeichnis.' $note $false '')
    }

    if ($AllowedSet.ContainsKey($nk)) {
        $c = if ($cat) { $cat } else { 'Benutzerdefiniert' }
        $n2 = if ($note) { $note } else { 'Benutzerdefiniert freigegeben - vor dem Schliessen pruefen.' }
        $r2 = if ($null -ne $CatalogEntry) { [string]$CatalogEntry.Risk } else { 'Medium' }
        return (& $mk $c $display $r2 $safe $true 'eligible' 'FREIGEGEBEN' 'Benutzerdefiniert freigegeben (Liste [12]).' $n2 $false '')
    }
    if ($null -ne $CatalogEntry -and [bool]$CatalogEntry.Eligible) {
        return (& $mk $cat $display $risk $safe $true 'eligible' 'BENUTZERAPP' 'Bekanntes Benutzerprogramm aus dem Katalog.' $note $false '')
    }
    return (& $mk 'Unbekannt' $display 'High' $false $false 'unknown' 'UNBEKANNT (GESCHUETZT)' 'Nicht im Katalog - nur ueber [12] bewusst freigeben.' '' $false '')
}

# -----------------------------------------------------------------------------
# Prozessanalyse
# -----------------------------------------------------------------------------
function Get-CleanStarProcessAnalysis {
    param($Config, $Snapshot, $AdaptersInfo = $null)
    if ($null -eq $Snapshot -or -not [bool]$Snapshot.Available) { return @() }
    if ($null -eq $AdaptersInfo) { $AdaptersInfo = Get-CleanStarAdapterInfo }

    $ctx = Get-CleanStarSafetyContext -Config $Config
    $fg = Get-CleanStarForegroundWindow
    $fgPid = 0; $fgFull = $false
    if ($null -ne $fg) { $fgPid = [int]$fg.Pid; $fgFull = [bool]$fg.IsFullscreen }

    $allProcs = @{}
    foreach ($p in @(Get-Process -ErrorAction SilentlyContinue)) { $allProcs[[int]$p.Id] = $p }

    $rows = New-Object System.Collections.ArrayList
    foreach ($pk in @($Snapshot.ProcessesByPid.Keys)) {
        $pidNum = [int]$pk
        if (-not $allProcs.ContainsKey($pidNum)) { continue }
        $proc = $allProcs[$pidNum]
        $pd = $Snapshot.ProcessesByPid[$pk]
        $name = [string]$proc.ProcessName
        if ([string]::IsNullOrWhiteSpace($name)) { continue }
        $nameKey = $name.ToLowerInvariant()
        $path = $null; try { $path = [string]$proc.Path } catch { $path = $null }
        if ([string]::IsNullOrWhiteSpace($path)) { $path = $null }
        $startTime = $null; try { $startTime = $proc.StartTime } catch { $startTime = $null }
        $sessionId = -1; try { $sessionId = [int]$proc.SessionId } catch { $sessionId = -1 }
        $hasWindow = $false; try { $hasWindow = ($proc.MainWindowHandle -ne [IntPtr]::Zero) } catch { $hasWindow = $false }
        $winTitle = ''; if ($hasWindow) { try { $winTitle = [string]$proc.MainWindowTitle } catch { $winTitle = '' } }
        $isOwn = $ctx.OwnIds.ContainsKey($pidNum)
        $catEntry = $null
        if ($ctx.CatalogIndex.ContainsKey($nameKey)) { $catEntry = $ctx.CatalogIndex[$nameKey] }
        $isFgFull = ($pidNum -eq $fgPid -and $fgFull)
        $game = Test-CleanStarGame -NameKey $nameKey -Path ([string]$path) -IsForegroundFullscreen $isFgFull -DedicatedBytes ([int64]$pd.DedicatedBytes) -WindowTitle $winTitle -Config $Config -CatalogEntry $catEntry -GameSet $ctx.GameSet
        $cls = Get-CleanStarClassification -NameKey $nameKey -Path $path -SessionId $sessionId -CurrentSessionId $ctx.CurrentSessionId -IsOwnProcess $isOwn -IsGame ([bool]$game.IsGame) -GameReason ([string]$game.Reason) -Config $Config -CatalogIndex $ctx.CatalogIndex -ProtectedNameSet $ctx.ProtectedNameSet -ProtectedPatterns $ctx.ProtectedPatterns -AllowedSet $ctx.AllowedSet -CatalogEntry $catEntry

        $adapterNames = @()
        foreach ($lk in @($pd.Adapters.Keys)) {
            $aName = $lk
            foreach ($a in @($Snapshot.Adapters)) { if ($a.LuidKey -ieq $lk) { $aName = $a.Name; break } }
            $adapterNames += $aName
        }
        $displayName = [string]$cls.DisplayName
        if ($null -eq $catEntry) { $displayName = $name }

        [void]$rows.Add(@{
            Name = $name; NameKey = $nameKey; PID = $pidNum; DisplayName = $displayName;
            DedicatedBytes = [int64]$pd.DedicatedBytes; SharedBytes = [int64]$pd.SharedBytes; CommittedBytes = [int64]$pd.CommittedBytes;
            TotalBytes = [int64]$pd.DedicatedBytes + [int64]$pd.SharedBytes;
            DedicatedMB = [math]::Round([double]$pd.DedicatedBytes / 1MB, 1);
            SharedMB = [math]::Round([double]$pd.SharedBytes / 1MB, 1);
            TotalMB = [math]::Round(([double]$pd.DedicatedBytes + [double]$pd.SharedBytes) / 1MB, 1);
            EngineUtilPct = [math]::Round([double]$pd.EngineUtilPct, 1);
            ActiveEngines = @($pd.Engines); EngineContexts = [int]$pd.EngineContexts;
            Adapters = @($adapterNames); PerAdapter = $pd.Adapters;
            Category = [string]$cls.Category; Risk = [string]$cls.Risk; SafeProfile = [bool]$cls.SafeProfile; Eligible = [bool]$cls.Eligible;
            Status = [string]$cls.Status; StatusLabel = [string]$cls.StatusLabel; ProtectedReason = [string]$cls.Reason; Note = [string]$cls.Note;
            IsGame = [bool]$cls.IsGame; GameReason = [string]$cls.GameReason;
            WindowTitle = $winTitle; HasWindow = $hasWindow; StartTime = $startTime; SessionId = $sessionId; Path = $path; IsOwnProcess = $isOwn
        })
    }
    return @($rows.ToArray() | Sort-Object -Property @{ Expression = { $_.TotalBytes }; Descending = $true }, @{ Expression = { $_.DedicatedBytes }; Descending = $true }, @{ Expression = { $_.Name }; Ascending = $true })
}

function Test-CleanStarEntryEligibleNow {
    param($Entry, $Context, $Proc)
    if ($null -eq $Proc) { return $false }
    $name = [string]$Proc.ProcessName
    $nameKey = $name.ToLowerInvariant()
    $path = $null; try { $path = [string]$Proc.Path } catch { $path = $null }
    if ([string]::IsNullOrWhiteSpace($path)) { $path = $null }
    $sessionId = -1; try { $sessionId = [int]$Proc.SessionId } catch { $sessionId = -1 }
    $isOwn = $Context.OwnIds.ContainsKey([int]$Entry.PID)
    $catEntry = $null
    if ($Context.CatalogIndex.ContainsKey($nameKey)) { $catEntry = $Context.CatalogIndex[$nameKey] }
    $game = Test-CleanStarGame -NameKey $nameKey -Path ([string]$path) -DedicatedBytes 0 -Config $Context.Config -CatalogEntry $catEntry -GameSet $Context.GameSet
    $cls = Get-CleanStarClassification -NameKey $nameKey -Path $path -SessionId $sessionId -CurrentSessionId $Context.CurrentSessionId -IsOwnProcess $isOwn -IsGame ([bool]$game.IsGame) -GameReason ([string]$game.Reason) -Config $Context.Config -CatalogIndex $Context.CatalogIndex -ProtectedNameSet $Context.ProtectedNameSet -ProtectedPatterns $Context.ProtectedPatterns -AllowedSet $Context.AllowedSet -CatalogEntry $catEntry
    return [bool]$cls.Eligible
}

# -----------------------------------------------------------------------------
# Kandidaten nach Profil gruppieren
# -----------------------------------------------------------------------------
function Get-CleanStarProcessGroups {
    param($Rows, $Config, [string]$ProfileName, $RunningGames = @(), [int]$MinMBOverride = 0)
    $result = @{ Profile = $ProfileName; Description = ''; ActionMode = 'Suggest'; ThresholdMB = 0; Candidates = @(); ExcludedLaunchers = @(); EligibleCount = 0; BelowThresholdCount = 0 }
    if ($null -eq $Config -or -not $Config.Profiles.ContainsKey($ProfileName)) { return $result }
    $profile = $Config.Profiles[$ProfileName]
    $threshold = [int]$profile.MinCandidateMB
    if ($MinMBOverride -gt 0) { $threshold = $MinMBOverride }
    $result.Description = [string]$profile.Description
    $result.ActionMode = [string]$profile.ActionMode
    $result.ThresholdMB = $threshold
    $hasGame = (@($RunningGames).Count -gt 0)
    $cats = @($profile.IncludeCategories)
    $onlySafe = [bool]$profile.OnlySafeProfileApps
    $needGameForLaunchers = [bool]$profile.RequireGameForLaunchers

    $excluded = New-Object System.Collections.ArrayList
    $eligibleRows = New-Object System.Collections.ArrayList
    $below = 0
    foreach ($r in @($Rows)) {
        if (-not [bool]$r.Eligible) { continue }
        if ([bool]$r.IsGame) { continue }
        if ($cats -notcontains [string]$r.Category) { continue }
        if ($onlySafe -and -not [bool]$r.SafeProfile) { continue }
        if (([string]$r.Category -eq 'Launcher') -and $needGameForLaunchers -and -not $hasGame) {
            [void]$excluded.Add($r); continue
        }
        if ([double]$r.TotalMB -lt $threshold) { $below++; continue }
        [void]$eligibleRows.Add($r)
    }

    $groups = @{}
    foreach ($r in $eligibleRows) {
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
    $cands = @($groups.Values | Sort-Object -Property @{ Expression = { $_.TotalBytes }; Descending = $true }, @{ Expression = { $_.NameKey }; Ascending = $true })
    foreach ($c in $cands) {
        $c.DedicatedMB = [math]::Round([double]$c.DedicatedBytes / 1MB, 1)
        $c.SharedMB = [math]::Round([double]$c.SharedBytes / 1MB, 1)
        $c.TotalMB = [math]::Round([double]$c.TotalBytes / 1MB, 1)
    }
    $result.Candidates = $cands
    $result.ExcludedLaunchers = @($excluded.ToArray() | Sort-Object -Property @{ Expression = { $_.TotalBytes }; Descending = $true })
    $result.BelowThresholdCount = $below
    $result.EligibleCount = $eligibleRows.Count
    return $result
}

function Resolve-CleanStarSelection {
    param([string]$InputText, [int]$Count)
    $res = @{ Valid = $true; Indices = @(); Cancelled = $false; Error = $null }
    if ($Count -le 0) { $res.Error = 'Keine Kandidaten vorhanden.'; $res.Valid = $false; return $res }
    $t = ([string]$InputText).Trim().ToLowerInvariant()
    if ([string]::IsNullOrWhiteSpace($t) -or @('0','n','nein','q','abbrechen','exit') -contains $t) { $res.Cancelled = $true; return $res }
    if (@('a','alle','all','*') -contains $t) { $res.Indices = @(1..$Count); return $res }
    $set = @{}
    foreach ($part in ($t -split '[,;\s]+')) {
        if ([string]::IsNullOrWhiteSpace($part)) { continue }
        if ($part -match '^(\d+)\s*-\s*(\d+)$') {
            $a = [int]$Matches[1]; $b = [int]$Matches[2]
            if ($a -gt $b) { $tmp = $a; $a = $b; $b = $tmp }
            if ($a -lt 1 -or $b -gt $Count) { $res.Valid = $false; $res.Error = "Bereich '$part' liegt ausserhalb von 1..$Count."; return $res }
            for ($i = $a; $i -le $b; $i++) { $set[$i] = $true }
        } elseif ($part -match '^\d+$') {
            $n = [int]$part
            if ($n -lt 1 -or $n -gt $Count) { $res.Valid = $false; $res.Error = "Nummer '$part' liegt ausserhalb von 1..$Count."; return $res }
            $set[$n] = $true
        } else {
            $res.Valid = $false; $res.Error = "Ungueltige Eingabe: '$part'."; return $res
        }
    }
    if ($set.Count -eq 0) { $res.Cancelled = $true; return $res }
    $res.Indices = @($set.Keys | Sort-Object)
    return $res
}

function Get-CleanStarBrowserOverview {
    param($Rows)
    $groups = @{}
    foreach ($r in @($Rows)) {
        if ([string]$r.Category -ne 'Browser' -or -not [bool]$r.Eligible) { continue }
        $k = [string]$r.NameKey
        if (-not $groups.ContainsKey($k)) {
            $groups[$k] = @{
                NameKey = $k; Name = [string]$r.Name; DisplayName = [string]$r.DisplayName; Category = 'Browser';
                Risk = [string]$r.Risk; SafeProfile = [bool]$r.SafeProfile; Note = [string]$r.Note;
                DedicatedBytes = [int64]0; SharedBytes = [int64]0; TotalBytes = [int64]0; EngineUtilPct = [double]0;
                ProcessCount = 0; WindowCount = 0; BackgroundCount = 0; Processes = @()
            }
        }
        $g = $groups[$k]
        $g.DedicatedBytes += [int64]$r.DedicatedBytes
        $g.SharedBytes += [int64]$r.SharedBytes
        $g.TotalBytes += [int64]$r.TotalBytes
        if ([double]$r.EngineUtilPct -gt [double]$g.EngineUtilPct) { $g.EngineUtilPct = [double]$r.EngineUtilPct }
        $g.ProcessCount += 1
        if ([bool]$r.HasWindow) { $g.WindowCount += 1 } else { $g.BackgroundCount += 1 }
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

# -----------------------------------------------------------------------------
# Prozess-Lebendpruefung (PID + Name + Startzeit + Sitzung)
# -----------------------------------------------------------------------------
function Get-CleanStarLiveProcess {
    param($Entry)
    if ($null -eq $Entry) { return $null }
    $proc = $null
    try { $proc = Get-Process -Id ([int]$Entry.PID) -ErrorAction Stop } catch { return $null }
    if ($null -eq $proc) { return $null }
    if ([string]$proc.ProcessName -ine [string]$Entry.Name) { return $null }
    if ($null -eq $Entry.StartTime) { return $null }
    $st = $null; try { $st = $proc.StartTime } catch { return $null }
    if ($null -eq $st) { return $null }
    if ($st -ne [datetime]$Entry.StartTime) { return $null }
    $sid = -1; try { $sid = [int]$proc.SessionId } catch { return $null }
    if ([int]$Entry.SessionId -gt 0 -and $sid -ne [int]$Entry.SessionId) { return $null }
    return $proc
}

function Test-CleanStarEntryExited {
    param($Entry)
    $proc = $null
    try { $proc = Get-Process -Id ([int]$Entry.PID) -ErrorAction Stop } catch { return $true }
    if ($null -eq $proc) { return $true }
    if ([string]$proc.ProcessName -ine [string]$Entry.Name) { return $true }
    if ($null -eq $Entry.StartTime) { return $false }
    $st = $null; try { $st = $proc.StartTime } catch { return $false }
    if ($null -eq $st) { return $false }
    if ($st -ne [datetime]$Entry.StartTime) { return $true }
    return $false
}

# -----------------------------------------------------------------------------
# Regulaeres Schliessen (nur CloseMainWindow, danach Wartezeit)
# -----------------------------------------------------------------------------
function Invoke-CleanStarGracefulClose {
    param($Entries, $Config, [string]$LogDir = '')
    $res = @{ Attempted = @(); NoWindow = @(); Exited = @(); Remaining = @(); Skipped = @() }
    $list = @($Entries)
    if ($list.Count -eq 0) { return $res }
    $ctx = Get-CleanStarSafetyContext -Config $Config
    $timeout = 8
    if ($null -ne $Config -and $Config.ContainsKey('Settings') -and $Config.Settings.ContainsKey('GracefulTimeoutSec')) { $timeout = [int]$Config.Settings.GracefulTimeoutSec }
    if ($timeout -lt 1) { $timeout = 1 }
    $attempted = New-Object System.Collections.ArrayList
    $noWindow = New-Object System.Collections.ArrayList
    $skipped = New-Object System.Collections.ArrayList
    $valid = New-Object System.Collections.ArrayList
    foreach ($e in $list) {
        $proc = Get-CleanStarLiveProcess -Entry $e
        if ($null -eq $proc) { [void]$skipped.Add(@{ Entry = $e; Reason = 'Prozess nicht mehr vorhanden oder PID/Startzeit geaendert' }); continue }
        if (-not (Test-CleanStarEntryEligibleNow -Entry $e -Context $ctx -Proc $proc)) {
            [void]$skipped.Add(@{ Entry = $e; Reason = 'Schutzstatus hat sich geaendert (nicht mehr freigegeben)' })
            if ($LogDir) { Write-CleanStarLog -LogDir $LogDir -Level WARN -Message ("Uebersprungen (Schutz): {0} PID {1}" -f $e.Name, $e.PID) }
            continue
        }
        [void]$valid.Add(@{ Entry = $e; Proc = $proc })
        $hwnd = [IntPtr]::Zero; try { $hwnd = $proc.MainWindowHandle } catch { $hwnd = [IntPtr]::Zero }
        if ($hwnd -ne [IntPtr]::Zero) {
            $sent = $false
            try { $sent = [bool]$proc.CloseMainWindow() } catch { $sent = $false }
            [void]$attempted.Add(@{ Entry = $e; Sent = $sent })
            if ($LogDir) { Write-CleanStarLog -LogDir $LogDir -Level ACTION -Message ("Regulaeres Schliessen angefordert: {0} ({1}) PID {2} - Fensteranfrage gesendet={3}" -f $e.DisplayName, $e.Name, $e.PID, $sent) }
        } else {
            [void]$noWindow.Add($e)
            if ($LogDir) { Write-CleanStarLog -LogDir $LogDir -Level INFO -Message ("Kein Hauptfenster: {0} ({1}) PID {2} - kein regulaeres Schliessen moeglich" -f $e.DisplayName, $e.Name, $e.PID) }
        }
    }
    if ($attempted.Count -gt 0 -and $valid.Count -gt 0) {
        $deadline = (Get-Date).AddSeconds($timeout)
        while ($true) {
            $alive = 0
            foreach ($v in $valid) { if (-not (Test-CleanStarEntryExited -Entry $v.Entry)) { $alive++ } }
            if ($alive -eq 0) { break }
            if ((Get-Date) -ge $deadline) { break }
            Start-Sleep -Milliseconds 250
        }
    }
    $exited = New-Object System.Collections.ArrayList
    $remaining = New-Object System.Collections.ArrayList
    foreach ($v in $valid) {
        if (Test-CleanStarEntryExited -Entry $v.Entry) {
            [void]$exited.Add($v.Entry)
            if ($LogDir) { Write-CleanStarLog -LogDir $LogDir -Level ACTION -Message ("Beendet (regulaer): {0} ({1}) PID {2}" -f $v.Entry.DisplayName, $v.Entry.Name, $v.Entry.PID) }
        } else { [void]$remaining.Add($v.Entry) }
    }
    $res.Attempted = @($attempted.ToArray()); $res.NoWindow = @($noWindow.ToArray()); $res.Skipped = @($skipped.ToArray())
    $res.Exited = @($exited.ToArray()); $res.Remaining = @($remaining.ToArray())
    return $res
}

# -----------------------------------------------------------------------------
# Erzwungenes Beenden (nur nach ausdruecklicher Bestaetigung; Stop-Process -Id)
# -----------------------------------------------------------------------------
function Invoke-CleanStarForceClose {
    param($Entries, $Config, [string]$LogDir = '')
    $res = @{ Closed = @(); Failed = @(); Skipped = @() }
    $list = @($Entries)
    if ($list.Count -eq 0) { return $res }
    $ctx = Get-CleanStarSafetyContext -Config $Config
    foreach ($e in $list) {
        $proc = Get-CleanStarLiveProcess -Entry $e
        if ($null -eq $proc) { $res.Skipped += @{ Entry = $e; Reason = 'Prozess nicht mehr vorhanden oder PID/Startzeit geaendert' }; continue }
        if (-not (Test-CleanStarEntryEligibleNow -Entry $e -Context $ctx -Proc $proc)) {
            $res.Skipped += @{ Entry = $e; Reason = 'Schutzstatus hat sich geaendert' }
            if ($LogDir) { Write-CleanStarLog -LogDir $LogDir -Level WARN -Message ("Erzwungenes Beenden uebersprungen (Schutz): {0} PID {1}" -f $e.Name, $e.PID) }
            continue
        }
        try {
            Stop-Process -Id ([int]$e.PID) -Force -ErrorAction Stop
            $res.Closed += $e
            if ($LogDir) { Write-CleanStarLog -LogDir $LogDir -Level ACTION -Message ("Beendet (erzwungen): {0} ({1}) PID {2}" -f $e.DisplayName, $e.Name, $e.PID) }
        } catch {
            $res.Failed += @{ Entry = $e; Error = $_.Exception.Message }
            if ($LogDir) { Write-CleanStarLog -LogDir $LogDir -Level ERROR -Message ("Erzwungenes Beenden fehlgeschlagen: {0} PID {1}: {2}" -f $e.Name, $e.PID, $_.Exception.Message) }
        }
    }
    return $res
}

# -----------------------------------------------------------------------------
# Vorher/Nachher-Vergleich
# -----------------------------------------------------------------------------
function Get-CleanStarCleanupComparison {
    param($Before, $After, $ClosedEntries = @(), $SelectedEntries = @(), [string]$ProfileName = '', [int]$ForceClosedCount = 0)
    $closed = @($ClosedEntries)
    $sel = @($SelectedEntries)
    $afterAvail = ($null -ne $After -and [bool]$After.Available)
    $b = $Before.Totals
    $a = $null; if ($afterAvail) { $a = $After.Totals }

    $closedRows = New-Object System.Collections.ArrayList
    $estDed = [int64]0; $estShr = [int64]0
    foreach ($e in $closed) {
        $d = [int64]$e.DedicatedBytes; $s = [int64]$e.SharedBytes
        $estDed += $d; $estShr += $s
        [void]$closedRows.Add(@{
            DisplayName = [string]$e.DisplayName; Name = [string]$e.Name; PID = [int]$e.PID;
            DedicatedBytes = $d; SharedBytes = $s; TotalBytes = ($d + $s);
            DedicatedMB = [math]::Round([double]$d / 1MB, 1); SharedMB = [math]::Round([double]$s / 1MB, 1);
            Method = [string]$e.Method
        })
    }

    $deltaDed = $null; $deltaShared = $null; $deltaUtil = $null; $pct = $null
    $afterSummary = $null
    if ($afterAvail) {
        $deltaDed = [int64]$a.TotalDedicatedUsedBytes - [int64]$b.TotalDedicatedUsedBytes
        $deltaShared = [int64]$a.TotalSharedUsedBytes - [int64]$b.TotalSharedUsedBytes
        $deltaUtil = [math]::Round([double]$a.EngineUtilPct - [double]$b.EngineUtilPct, 1)
        if ([int64]$b.TotalDedicatedUsedBytes -gt 0) { $pct = [math]::Round(((-1.0 * [double]$deltaDed) / [double]$b.TotalDedicatedUsedBytes) * 100.0, 1) } else { $pct = [double]0 }
        $afterSummary = @{
            DedicatedTotalBytes = [int64]$a.TotalDedicatedBytes; DedicatedUsedBytes = [int64]$a.TotalDedicatedUsedBytes;
            DedicatedFreeBytes = [int64]$a.TotalDedicatedFreeBytes; SharedLimitBytes = [int64]$a.TotalSharedLimitBytes;
            SharedUsedBytes = [int64]$a.TotalSharedUsedBytes; EngineUtilPct = [double]$a.EngineUtilPct;
            ProcessDedicatedSumBytes = [int64]$a.ProcessDedicatedSumBytes; ReservedOverheadBytes = [int64]$a.ReservedOverheadBytes
        }
    }

    $adpRows = New-Object System.Collections.ArrayList
    foreach ($ba in @($Before.Adapters)) {
        $aa = $null
        if ($afterAvail) {
            foreach ($x in @($After.Adapters)) {
                if ($ba.LuidKey -and $x.LuidKey -ieq $ba.LuidKey) { $aa = $x; break }
                if (-not $ba.LuidKey -and $x.Name -eq $ba.Name) { $aa = $x; break }
            }
        }
        $aUsed = $null; $aFree = $null; $aDelta = $null
        if ($null -ne $aa) {
            $aUsed = [int64]$aa.DedicatedUsedBytes; $aFree = $aa.DedicatedFreeBytes
            $aDelta = [int64]$aUsed - [int64]$ba.DedicatedUsedBytes
        }
        [void]$adpRows.Add(@{
            Name = [string]$ba.Name; LuidKey = [string]$ba.LuidKey; Vendor = [string]$ba.Vendor; IsSoftware = [bool]$ba.IsSoftware;
            BeforeUsedBytes = [int64]$ba.DedicatedUsedBytes; BeforeFreeBytes = $ba.DedicatedFreeBytes; BeforeTotalBytes = [int64]$ba.DedicatedTotalBytes;
            AfterUsedBytes = $aUsed; AfterFreeBytes = $aFree; DeltaBytes = $aDelta
        })
    }

    return @{
        Timestamp = (Get-Date); ProfileName = $ProfileName;
        Before = @{
            DedicatedTotalBytes = [int64]$b.TotalDedicatedBytes; DedicatedUsedBytes = [int64]$b.TotalDedicatedUsedBytes;
            DedicatedFreeBytes = [int64]$b.TotalDedicatedFreeBytes; SharedLimitBytes = [int64]$b.TotalSharedLimitBytes;
            SharedUsedBytes = [int64]$b.TotalSharedUsedBytes; EngineUtilPct = [double]$b.EngineUtilPct;
            ProcessDedicatedSumBytes = [int64]$b.ProcessDedicatedSumBytes; ReservedOverheadBytes = [int64]$b.ReservedOverheadBytes
        };
        After = $afterSummary;
        DeltaDedicatedUsedBytes = $deltaDed; MeasuredFreedDedicatedBytes = if ($afterAvail) { -1 * $deltaDed } else { $null };
        DeltaSharedUsedBytes = $deltaShared; MeasuredFreedSharedBytes = if ($afterAvail) { -1 * $deltaShared } else { $null };
        DeltaEngineUtilPct = $deltaUtil; PercentOfUsedDedicatedFreed = $pct;
        SelectedCount = $sel.Count; ClosedCount = $closedRows.Count; ForceClosedCount = $ForceClosedCount;
        ClosedEntries = @($closedRows.ToArray());
        EstimatedFreedDedicatedBytes = $estDed; EstimatedFreedSharedBytes = $estShr; EstimatedFreedTotalBytes = ($estDed + $estShr);
        AdapterComparison = @($adpRows.ToArray());
        Note = 'Windows und Grafiktreiber reservieren GPU-Speicher dynamisch. Die gemessene Differenz kann daher von der Summe der beendeten Prozesse abweichen. Es wird keine garantierte VRAM-Freigabe zugesichert.'
    }
}

function Save-CleanStarComparison {
    param($Comparison, [string]$LogDir)
    if ($null -eq $Comparison -or [string]::IsNullOrWhiteSpace($LogDir)) { return $null }
    try {
        if (-not (Test-Path -LiteralPath $LogDir)) { [void](New-Item -ItemType Directory -Path $LogDir -Force -ErrorAction Stop) }
        $record = @{
            Timestamp = ([datetime]$Comparison.Timestamp).ToString('o'); ProfileName = [string]$Comparison.ProfileName;
            Before = $Comparison.Before; After = $Comparison.After;
            DeltaDedicatedUsedBytes = $Comparison.DeltaDedicatedUsedBytes; MeasuredFreedDedicatedBytes = $Comparison.MeasuredFreedDedicatedBytes;
            DeltaSharedUsedBytes = $Comparison.DeltaSharedUsedBytes; MeasuredFreedSharedBytes = $Comparison.MeasuredFreedSharedBytes;
            DeltaEngineUtilPct = $Comparison.DeltaEngineUtilPct; PercentOfUsedDedicatedFreed = $Comparison.PercentOfUsedDedicatedFreed;
            SelectedCount = $Comparison.SelectedCount; ClosedCount = $Comparison.ClosedCount; ForceClosedCount = $Comparison.ForceClosedCount;
            EstimatedFreedDedicatedBytes = $Comparison.EstimatedFreedDedicatedBytes; EstimatedFreedSharedBytes = $Comparison.EstimatedFreedSharedBytes;
            EstimatedFreedTotalBytes = $Comparison.EstimatedFreedTotalBytes; ClosedEntries = $Comparison.ClosedEntries;
            AdapterComparison = $Comparison.AdapterComparison; Note = [string]$Comparison.Note
        }
        $json = $record | ConvertTo-Json -Depth 8
        $path = Join-Path $LogDir 'vram-cleanstar_last-comparison.json'
        [IO.File]::WriteAllText($path, $json, (New-Object System.Text.UTF8Encoding($false)))
        return $path
    } catch { return $null }
}

function Get-CleanStarLastComparison {
    param([string]$LogDir)
    if ([string]::IsNullOrWhiteSpace($LogDir)) { return $null }
    $path = Join-Path $LogDir 'vram-cleanstar_last-comparison.json'
    if (-not (Test-Path -LiteralPath $path)) { return $null }
    try {
        $raw = [IO.File]::ReadAllText($path, [Text.Encoding]::UTF8)
        if ([string]::IsNullOrWhiteSpace($raw)) { return $null }
        return (ConvertTo-CleanStarHashtable -InputObject ($raw | ConvertFrom-Json))
    } catch { return $null }
}

# -----------------------------------------------------------------------------
# Externe Herstellertools (optional, mit Timeout)
# -----------------------------------------------------------------------------
function Invoke-CleanStarExternalTool {
    param([string]$FilePath, [string]$Arguments = '', [int]$TimeoutSec = 8)
    $res = @{ Success = $false; TimedOut = $false; ExitCode = $null; Output = ''; Error = ''; FilePath = $FilePath; Arguments = $Arguments }
    if ([string]::IsNullOrWhiteSpace($FilePath)) { $res.Error = 'Kein Toolpfad angegeben.'; return $res }
    $proc = $null
    try {
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $FilePath; $psi.Arguments = $Arguments; $psi.UseShellExecute = $false
        $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.CreateNoWindow = $true
        $proc = New-Object System.Diagnostics.Process
        $proc.StartInfo = $psi
        if (-not $proc.Start()) { $res.Error = 'Prozess konnte nicht gestartet werden.'; return $res }
        $outTask = $proc.StandardOutput.ReadToEndAsync()
        $errTask = $proc.StandardError.ReadToEndAsync()
        $ms = [math]::Max(1000, $TimeoutSec * 1000)
        $exited = $proc.WaitForExit($ms)
        if (-not $exited) {
            $res.TimedOut = $true
            try { $proc.Kill() } catch { }
            try { [void]$proc.WaitForExit(2000) } catch { }
        } else {
            $res.ExitCode = [int]$proc.ExitCode
            $res.Success = ($res.ExitCode -eq 0)
        }
        try { $res.Output = [string]$outTask.Result } catch { $res.Output = '' }
        try { $res.Error = [string]$errTask.Result } catch { $res.Error = '' }
        if ($res.TimedOut -and -not $res.Error) { $res.Error = "Zeitlimit ($TimeoutSec s) ueberschritten - Tool wurde beendet." }
    } catch {
        $res.Error = $_.Exception.Message
    } finally {
        if ($null -ne $proc) { try { $proc.Dispose() } catch { } }
    }
    return $res
}

function Get-CleanStarTdrEvents {
    param([int]$Days = 7)
    $res = @{ Available = $true; Count = 0; Events = @(); Error = $null; Days = $Days }
    try {
        $since = (Get-Date).AddDays(-1 * [math]::Abs($Days))
        $evts = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 4101; StartTime = $since } -MaxEvents 20 -ErrorAction Stop)
        $list = New-Object System.Collections.ArrayList
        foreach ($ev in $evts) {
            [void]$list.Add(@{ TimeCreated = $ev.TimeCreated; ProviderName = [string]$ev.ProviderName; Id = [int]$ev.Id; Message = ([string]$ev.Message).Trim() })
        }
        $res.Count = $list.Count
        $res.Events = @($list.ToArray())
    } catch {
        $msg = $_.Exception.Message
        if ($msg -match 'No events were found|keine Ereignisse|Keine Ereignisse') { $res.Available = $true; $res.Count = 0; $res.Events = @() }
        else { $res.Available = $false; $res.Error = $msg }
    }
    return $res
}

# -----------------------------------------------------------------------------
# Datenbasierte Empfehlungen (aendert nichts)
# -----------------------------------------------------------------------------
function Get-CleanStarRecommendations {
    param($Config, $Snapshot, $Rows, $AdaptersInfo = $null)
    $recs = New-Object System.Collections.ArrayList
    $add = { param([string]$prio, [string]$title, [string]$detail) [void]$recs.Add(@{ Priority = $prio; Title = $title; Detail = $detail }) }
    if ($null -eq $AdaptersInfo) { $AdaptersInfo = Get-CleanStarAdapterInfo }
    $rowsArr = @($Rows)
    $eligibleRows = @($rowsArr | Where-Object { $_.Eligible -and -not $_.IsGame })
    $eligible = @(
        $eligibleRows | Group-Object -Property NameKey | ForEach-Object {
            $g = @($_.Group)
            $first = $g[0]
            $sumBytes = [int64]0
            foreach ($r in $g) { $sumBytes += [int64]$r.TotalBytes }
            @{
                DisplayName = [string]$first.DisplayName; NameKey = [string]$first.NameKey; Category = [string]$first.Category
                TotalBytes = $sumBytes; TotalMB = [math]::Round($sumBytes / 1MB, 1); ProcessCount = $g.Count
            }
        } | Sort-Object -Property @{ Expression = { $_.TotalBytes }; Descending = $true }
    )
    $games = @($rowsArr | Where-Object { $_.IsGame })
    $browsers = @($eligible | Where-Object { $_.Category -eq 'Browser' })
    $overlays = @($rowsArr | Where-Object { $_.Category -eq 'OverlayCapture' })
    $rgb = @($eligible | Where-Object { $_.Category -eq 'RgbMonitoring' -or $_.Category -eq 'Widget' })

    if ($null -ne $Snapshot -and [bool]$Snapshot.Available) {
        $tot = $Snapshot.Totals
        $total = [int64]$tot.TotalDedicatedBytes; $used = [int64]$tot.TotalDedicatedUsedBytes; $free = [int64]$tot.TotalDedicatedFreeBytes; $shared = [int64]$tot.TotalSharedUsedBytes
        if ($total -gt 0) {
            $freePct = [math]::Round(($free / [double]$total) * 100.0, 1)
            $usedMB = [math]::Round($used / 1MB, 1); $freeMB = [math]::Round($free / 1MB, 1); $totalMB = [math]::Round($total / 1MB, 1)
            if ($free -lt 512MB -or $freePct -lt 10.0) {
                & $add 'Hoch' 'Dedizierter VRAM fast voll' ("Belegt: {0} MB von {1} MB, frei: {2} MB ({3}%). Gepruefte Hintergrundprogramme ueber [3] oder [4] schliessen." -f $usedMB, $totalMB, $freeMB, $freePct)
            } elseif ($freePct -lt 25.0) {
                & $add 'Mittel' 'Dedizierter VRAM zu gut einem Viertel belegt' ("Belegt: {0} MB von {1} MB, frei: {2} MB ({3}%)." -f $usedMB, $totalMB, $freeMB, $freePct)
            } else {
                & $add 'Info' 'VRAM-Druck gering' ("Belegt: {0} MB von {1} MB, frei: {2} MB ({3}%)." -f $usedMB, $totalMB, $freeMB, $freePct)
            }
        } else {
            & $add 'Info' 'Gesamtgroesse des dedizierten VRAM nicht ermittelbar' 'DXGI/CIM lieferten keine nutzbare Gesamtgroesse. Belegte Werte stammen aus den WDDM-Leistungsindikatoren.'
        }
        if ($shared -ge 512MB) {
            & $add 'Mittel' 'Shared-GPU-Speicher stark belegt' ("Shared belegt: {0} MB. Hoher Shared-Anteil bedeutet, dass Daten aus dem dedizierten VRAM in den Systemspeicher ausgelagert wurden." -f [math]::Round($shared / 1MB, 1))
        }
    } else {
        & $add 'Info' 'Keine GPU-Messdaten verfuegbar' 'Weder WMI-GPU-Leistungsklassen noch Get-Counter lieferten Daten. Siehe [1] und Protokolle [16].'
    }

    if ($eligible.Count -gt 0) {
        $top = @($eligible | Select-Object -First 3)
        $txt = ($top | ForEach-Object { "{0} ({1} MB)" -f $_.DisplayName, $_.TotalMB }) -join ', '
        & $add 'Mittel' 'Groesste freigegebene Benutzerprogramme' ("$txt. Schliessen ueber [3], [4] oder [6] - nur nach ausdruecklicher Bestaetigung.")
    }
    if ($browsers.Count -gt 0) {
        $sum = [int64]0; foreach ($x in $browsers) { $sum += [int64]$x.TotalBytes }
        $names = ($browsers | Select-Object -First 3 | ForEach-Object { $_.DisplayName }) -join ', '
        & $add 'Mittel' 'Browser mit GPU-Speicherverbrauch' ("{0} belegen zusammen {1} MB (groesste: {2}). Ueber [5] pruefen; Hardwarebeschleunigung ist optional und kein Muss. Tabs nie ohne Bestaetigung beenden." -f $browsers.Count, [math]::Round($sum / 1MB, 1), $names)
    }
    if ($games.Count -gt 0) {
        $gn = @($games | ForEach-Object { $_.DisplayName } | Select-Object -Unique) -join ', '
        & $add 'Info' 'Laufende Spiele erkannt und geschuetzt' ("Erkannt: {0}. Spiele werden niemals automatisch beendet; Game-Launcher werden im Gaming-Profil nur bei erkanntem Spiel vorgeschlagen." -f $gn)
    }
    if ($overlays.Count -gt 0) {
        $on = @($overlays | ForEach-Object { $_.DisplayName } | Select-Object -Unique) -join ', '
        & $add 'Info' 'Overlay-/Aufnahmeprogramme aktiv' ("Erkannt: {0}. Pruefen, ob Aufnahme oder Overlay gerade benoetigt wird; geschuetzte Hersteller-Overlays nur in deren App deaktivieren." -f $on)
    }
    if ($rgb.Count -gt 0) {
        $rn = @($rgb | ForEach-Object { $_.DisplayName } | Select-Object -Unique) -join ', '
        & $add 'Info' 'RGB-/Monitoring-/Widget-Software aktiv' ("Erkannt: {0}. Vor dem Schliessen pruefen, ob Luefter- oder Kuehlungssteuerung davon abhaengt." -f $rn)
    }

    $appCapture = $null; $histCapture = $null
    try {
        $gd = Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' -ErrorAction Stop
        if ($gd.PSObject.Properties['AppCaptureEnabled']) { $appCapture = [int]$gd.AppCaptureEnabled }
        if ($gd.PSObject.Properties['HistoricalCaptureEnabled']) { $histCapture = [int]$gd.HistoricalCaptureEnabled }
    } catch { }
    if ($appCapture -eq 1 -or $histCapture -eq 1) {
        & $add 'Mittel' 'Xbox-Game-Bar-Hintergrundaufzeichnung aktiv' 'Windows-Einstellungen -> Gaming -> Captures: Hintergrundaufzeichnung deaktivieren kann Aufnahme-Overhead und GPU-Last reduzieren. Nur Empfehlung - das Tool aendert nichts.'
    }

    $hags = $null
    if ($AdaptersInfo -is [System.Collections.IDictionary] -and $AdaptersInfo.ContainsKey('Hags')) { $hags = $AdaptersInfo.Hags }
    if ($null -ne $hags -and [bool]$hags.Available) {
        if ([bool]$hags.Enabled) {
            & $add 'Info' 'Hardwarebeschleunigte GPU-Planung (HAGS) aktiv' 'HAGS kann die VRAM-Reservierung leicht erhoehen, senkt aber oft die Latenz. Nicht automatisch aendern; nur bei Bedarf in Windows-Einstellungen testen.'
        } else {
            & $add 'Info' 'Hardwarebeschleunigte GPU-Planung (HAGS) deaktiviert' 'HAGS kann bei einigen Spielen Latenz/VRAM-Verwaltung verbessern, ist aber kein VRAM-Cleaner. Nur bei Bedarf testen.'
        }
    }

    $hwAdapters = @($AdaptersInfo.Adapters | Where-Object { -not $_.IsSoftware })
    if ($hwAdapters.Count -gt 1) {
        & $add 'Info' 'Mehrere Grafikadapter erkannt' 'Windows-Einstellungen -> System -> Anzeige -> Grafik: einzelnen Apps kann der dedizierte Grafikadapter zugeordnet werden, damit sie keinen Speicher auf der iGPU belegen.'
    }
    foreach ($a in $hwAdapters) {
        if ($null -ne $a.DriverDate) {
            try {
                $age = ((Get-Date) - [datetime]$a.DriverDate).TotalDays
                if ($age -gt 365) {
                    & $add 'Info' ("Grafiktreiber aelter als 12 Monate: {0}" -f $a.Name) ("Treiberversion {0} vom {1:dd.MM.yyyy}. Ein Treiberupdate kann Speicherverwaltung und Stabilitaet verbessern - nur Empfehlung, keine automatische Aenderung." -f $a.DriverVersion, [datetime]$a.DriverDate)
                }
            } catch { }
        }
    }

    & $add 'Info' 'Kein Fake-VRAM-Cleaner' 'Dieses Tool leert bewusst weder RAM noch temporaere Dateien oder Dateisystem-Caches. Solche Aktionen werden hier nicht als VRAM-Freigabe ausgegeben. Ein manueller Grafiktreiber-Neustart (Win+Strg+Umschalt+B) kann haengende GPU-Zustaende loesen, ist aber kein VRAM-Cleaner und wird nicht automatisiert.'
    return @($recs.ToArray())
}

function Find-CleanStarVendorTool {
    param([ValidateSet('nvidia-smi', 'xpu-smi', 'amd-smi')][string]$Name)
    $candidates = New-Object System.Collections.ArrayList
    $cmd = Get-Command -Name $Name -ErrorAction SilentlyContinue
    if ($null -ne $cmd -and $cmd.Source) { [void]$candidates.Add([string]$cmd.Source) }
    switch ($Name) {
        'nvidia-smi' {
            [void]$candidates.Add((Join-Path $env:SystemRoot 'System32\nvidia-smi.exe'))
            [void]$candidates.Add('C:\Program Files\NVIDIA Corporation\NVSMI\nvidia-smi.exe')
        }
        'xpu-smi' {
            [void]$candidates.Add((Join-Path $env:SystemRoot 'System32\xpu-smi.exe'))
            [void]$candidates.Add('C:\Program Files\Intel\xpu-smi.exe')
        }
        'amd-smi' {
            [void]$candidates.Add((Join-Path $env:SystemRoot 'System32\amd-smi.exe'))
        }
    }
    foreach ($c in $candidates) {
        if (-not [string]::IsNullOrWhiteSpace($c) -and (Test-Path -LiteralPath $c -PathType Leaf)) { return $c }
    }
    return $null
}

Export-ModuleMember -Function @(
    'ConvertTo-CleanStarHashtable', 'ConvertTo-CleanStarProcessName', 'ConvertTo-CleanStarProcessNameList', 'Format-CleanStarMB',
    'Merge-CleanStarConfig', 'Get-CleanStarConfig', 'Save-CleanStarConfig', 'Get-CleanStarLogDir', 'Write-CleanStarLog',
    'Initialize-CleanStarInterop', 'Get-CleanStarForegroundWindow', 'Get-CleanStarDxgiAdapters', 'Get-CleanStarRegistryGpuEntries',
    'Get-CleanStarVendorFromIds', 'Get-CleanStarHagsStatus', 'Get-CleanStarAdapterInfo',
    'ConvertFrom-CleanStarProcessInstance', 'ConvertFrom-CleanStarEngineInstance', 'ConvertFrom-CleanStarAdapterInstance',
    'Get-CleanStarWmiSnapshotData', 'Get-CleanStarCounterSnapshotData', 'Get-CleanStarSnapshot',
    'Get-CleanStarGameSet', 'Test-CleanStarGame', 'Get-CleanStarOwnProcessIds', 'Get-CleanStarSafetyContext', 'Get-CleanStarClassification',
    'Get-CleanStarProcessAnalysis', 'Test-CleanStarEntryEligibleNow', 'Get-CleanStarProcessGroups', 'Resolve-CleanStarSelection', 'Get-CleanStarBrowserOverview',
    'Get-CleanStarLiveProcess', 'Test-CleanStarEntryExited', 'Invoke-CleanStarGracefulClose', 'Invoke-CleanStarForceClose',
    'Get-CleanStarCleanupComparison', 'Save-CleanStarComparison', 'Get-CleanStarLastComparison',
    'Invoke-CleanStarExternalTool', 'Get-CleanStarTdrEvents', 'Get-CleanStarRecommendations', 'Find-CleanStarVendorTool'
)







