param([switch]$Uninstall)
. "$PSScriptRoot\common.ps1"

Get-Process pwsh -ErrorAction SilentlyContinue |
    Where-Object { $_.Id -ne $PID -and $_.CommandLine -match '\\(Quomi|Kota)\\' } |
    Stop-Process -Force

if ($Uninstall) {
    Get-ClaudeAccounts | ForEach-Object { Remove-ClaudeStatusline $_ }
    Set-Startup $false
    Remove-Item (Get-ShortcutPath 'Desktop') -ErrorAction SilentlyContinue
    return
}

$old = "$env:LOCALAPPDATA\Kota"
if (Test-Path $old) {
    foreach ($folder in 'Desktop', 'Startup') {
        Remove-Item (Join-Path ([Environment]::GetFolderPath($folder)) 'Kota.lnk') -ErrorAction SilentlyContinue
    }
    if ((Test-Path "$old\size.txt") -and -not (Test-Path "$AppDir\size.txt")) { Copy-Item "$old\size.txt" $AppDir }
    Remove-Item $old -Recurse -Force
}

New-QuomiShortcut 'Desktop'
if (Test-Path (Get-ShortcutPath 'Startup')) { Set-Startup $true }
