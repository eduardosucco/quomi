$ErrorActionPreference = 'Stop'
$target = "$env:LOCALAPPDATA\Quomi"

Get-Process pwsh -ErrorAction SilentlyContinue |
    Where-Object { $_.Id -ne $PID -and $_.CommandLine -match '\\(Quomi|Kota)\\' } |
    Stop-Process -Force

Remove-Item "$target\uninstall.exe" -ErrorAction SilentlyContinue
Remove-Item 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Quomi' -Recurse -ErrorAction SilentlyContinue

New-Item -ItemType Directory -Force $target | Out-Null
Get-ChildItem $PSScriptRoot -Exclude 'install.ps1' | Copy-Item -Destination $target -Recurse -Force
Get-ChildItem $target -Recurse -File | Unblock-File

& "$target\setup.ps1"
. "$target\common.ps1"
Invoke-Item (Get-ShortcutPath 'Desktop')
Write-Host 'Quomi instalado. Opções: botão direito no widget > Configurações.'
