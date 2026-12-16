$target = "$env:LOCALAPPDATA\Kota"
New-Item -ItemType Directory -Force $target | Out-Null
Copy-Item "$PSScriptRoot\src\*" $target -Recurse -Force
Copy-Item "$PSScriptRoot\assets\kota.ico", "$PSScriptRoot\assets\logo.svg" $target -Force
Get-ChildItem $target -Recurse -File | Unblock-File

$shell = New-Object -ComObject WScript.Shell
foreach ($folder in 'Desktop', 'Startup') {
    $shortcut = $shell.CreateShortcut((Join-Path ([Environment]::GetFolderPath($folder)) 'Kota.lnk'))
    $shortcut.TargetPath = 'conhost.exe'
    $shortcut.Arguments = "--headless `"$PSHOME\pwsh.exe`" -NoProfile -File `"$target\usage-widget.ps1`""
    $shortcut.IconLocation = "$target\kota.ico"
    $shortcut.Save()
}

Invoke-Item (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Kota.lnk')
Write-Host 'Kota instalado. Ele inicia junto com o Windows.'
