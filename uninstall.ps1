Get-Process pwsh -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -like '*\Kota\*' } |
    Stop-Process -Force
foreach ($folder in 'Desktop', 'Startup') {
    Remove-Item (Join-Path ([Environment]::GetFolderPath($folder)) 'Kota.lnk') -ErrorAction SilentlyContinue
}
Remove-Item "$env:LOCALAPPDATA\Kota" -Recurse -Force -ErrorAction SilentlyContinue
Write-Host 'Kota removido. Suas contas e logins não foram alterados.'
