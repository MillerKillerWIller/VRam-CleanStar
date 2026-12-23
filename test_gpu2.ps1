$counters = Get-Counter -ListSet 'GPU Process Memory' -ErrorAction SilentlyContinue
$paths = $counters.Paths | Where-Object { $_ -match '\\Dedicated Usage$' }
$samples = Get-Counter -Counter $paths -MaxSamples 1 -ErrorAction SilentlyContinue

$adapters = @()
$procMem = @{}

foreach ($sample in $samples.CounterSamples) {
    # Adapter
    if ($sample.Path -match 'gpu process memory\(pid_(\d+)_luid_([^\)]+)\)') {
        $adapterName = $matches[2]
        if (-not ($adapters | Where-Object { $_.Name -eq $adapterName })) {
            $adapters += @{ Name = $adapterName; Index = $adapters.Count }
        }
    }
    # Process memory
    if ($sample.Path -match 'gpu process memory\(pid_(\d+)_luid_([^\)]+)\)') {
        $pid = [int]$matches[1]
        $bytes = [long]$sample.CookedValue
        if (-not $procMem.ContainsKey($pid)) { $procMem[$pid] = 0 }
        $procMem[$pid] += $bytes
    }
}

Write-Host "Adapters: $($adapters.Count)"
foreach ($a in $adapters) { Write-Host "  [$($a.Index)] $($a.Name)" }

Write-Host "`nProcesses with VRAM: $($procMem.Count)"
foreach ($pid in $procMem.Keys) {
    $mb = [math]::Round($procMem[$pid] / 1MB, 1)
    Write-Host "  PID $pid = $mb MB"
}