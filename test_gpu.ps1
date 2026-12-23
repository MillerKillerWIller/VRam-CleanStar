$c = Get-Counter -ListSet 'GPU Process Memory' -ErrorAction SilentlyContinue
$paths = $c.Paths | Where-Object { $_ -match 'Dedicated Usage' }
$s = Get-Counter -Counter $paths -MaxSamples 1 -ErrorAction SilentlyContinue
$s.CounterSamples | Where-Object { $_.CookedValue -gt 0 } | Select-Object Path, CookedValue