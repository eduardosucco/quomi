$Providers = [ordered]@{
    claude  = @{ Label = 'Claude'; Ready = $true; Limits = '5h', '7d' }
    chatgpt = @{ Label = 'ChatGPT'; Ready = $false }
    gemini  = @{ Label = 'Gemini'; Ready = $false }
}
foreach ($providerId in @($Providers.Keys)) {
    if ($Providers[$providerId].Ready) { . "$PSScriptRoot\providers\$providerId.ps1" }
}
$AppDir = $PSScriptRoot

function Get-ReadyProviders { $Providers.Keys | Where-Object { $Providers[$_].Ready } }

function Get-ConnectedAccounts {
    foreach ($provider in Get-ReadyProviders) {
        & "Get-$($provider)Accounts" | Where-Object connected
    }
}

function Open-PrivateWindow($url) {
    $browsers = @{
        ChromeHTML = 'chrome.exe', '--incognito'
        MSEdgeHTM  = 'msedge.exe', '--inprivate'
        BraveHTML  = 'brave.exe', '--incognito'
        FirefoxURL = 'firefox.exe', '-private-window'
    }
    $progId = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\Shell\Associations\UrlAssociations\https\UserChoice').ProgId
    $key = $browsers.Keys | Where-Object { $progId -like "$_*" } | Select-Object -First 1
    $exe, $flag = if ($key) { $browsers[$key] } else { 'msedge.exe', '--inprivate' }
    Start-Process $exe -ArgumentList $flag, $url
}

function Get-ShortcutPath($folder) {
    Join-Path ([Environment]::GetFolderPath($folder)) 'Quomi.lnk'
}

function New-QuomiShortcut($folder) {
    $shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut((Get-ShortcutPath $folder))
    $shortcut.TargetPath = 'conhost.exe'
    $shortcut.Arguments = "--headless `"$PSHOME\pwsh.exe`" -NoProfile -File `"$AppDir\usage-widget.ps1`""
    $shortcut.IconLocation = "$AppDir\quomi.ico"
    $shortcut.Save()
}

function Set-Startup($enabled) {
    if ($enabled) { New-QuomiShortcut 'Startup' }
    else { Remove-Item (Get-ShortcutPath 'Startup') -ErrorAction SilentlyContinue }
}

function Start-AccountManager {
    $server = "$AppDir\accounts-server.ps1"
    Start-Process conhost.exe -ArgumentList '--headless', "`"$PSHOME\pwsh.exe`"", '-NoProfile', '-File', "`"$server`""
}
