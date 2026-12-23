Import-Module .\VRAM-CleanStar.Catalog.psm1 -Force
$c = Get-CleanStarCatalog
Write-Host "Total entries: $($c.Count)"
$c | Where-Object { $_.Key -eq 'avirabrowser' -or $_.Key -eq 'opencode' -or $_.Key -eq 'msedgewebview2' } | ForEach-Object {
    Write-Host "Key=$($_.Key), Name=$($_.Name), Category=$($_.Category), Eligible=$($_.Eligible), Risk=$($_.Risk)"
}