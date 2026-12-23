Import-Module .\VRAM-CleanStar.Catalog.psm1 -Force
$c = Get-CleanStarCatalog
$c | Where-Object { $_.Key -like '*edge*' -or $_.Key -like '*webview*' } | ForEach-Object {
    Write-Host "Key=$($_.Key), Name=$($_.Name), Category=$($_.Category), Eligible=$($_.Eligible), Risk=$($_.Risk)"
}