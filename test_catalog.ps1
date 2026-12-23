Import-Module .\VRAM-CleanStar.Catalog.psm1 -Force
$c = Get-CleanStarCatalog
$c | Where-Object { $_.Key -eq 'avirabrowser' -or $_.Key -eq 'opencode' -or $_.Key -eq 'msedgewebview2' } | Select-Object Key, Name, Category, Eligible, Risk