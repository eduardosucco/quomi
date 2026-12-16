$Providers = [ordered]@{
    claude = @{ Label = 'Claude'; Command = 'claude'; MultiAccount = $true; Install = 'https://code.claude.com/docs/en/setup' }
    codex  = @{ Label = 'ChatGPT'; Command = 'codex'; MultiAccount = $true; Install = 'https://developers.openai.com/codex/cli' }
    gemini = @{ Label = 'Gemini'; Command = 'agy'; MultiAccount = $false; OptIn = $true; Install = 'https://antigravity.google/docs/cli/install' }
}
foreach ($providerId in @($Providers.Keys)) { . "$PSScriptRoot\providers\$providerId.ps1" }
$AppDir = $PSScriptRoot

function Get-CliPath($command) {
    (Get-Command $command -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
}

function Test-Provider($id) { [bool](Get-CliPath $Providers[$id].Command) }

function Test-Option($name) { Test-Path "$AppDir\options\$name" }

function Set-Option($name, $enabled) {
    $path = "$AppDir\options\$name"
    if ($enabled) { New-Item -ItemType File -Force $path | Out-Null }
    else { Remove-Item $path -ErrorAction SilentlyContinue }
}

function Test-ProviderEnabled($id) { -not $Providers[$id].OptIn -or (Test-Option $id) }

function Get-ConnectedAccounts {
    foreach ($id in $Providers.Keys) {
        if ((Test-ProviderEnabled $id) -and (Test-Provider $id)) { & "Get-$($id)Accounts" | Where-Object connected }
    }
}

function Get-AccountNames($prefix, $markers) {
    ''
    Get-ChildItem $env:USERPROFILE -Directory -Force -Filter "$prefix-*" |
        Where-Object { $dir = $_.FullName; $markers | Where-Object { Test-Path "$dir\$_" } } |
        ForEach-Object { $_.Name.Substring($prefix.Length + 1) } |
        Where-Object { $_ -cmatch '^[a-z0-9-]{1,20}$' }
}

function New-Account($provider, $name, $dir, $connected) {
    [pscustomobject]@{
        provider  = $provider
        name      = $name
        label     = if ($name) { $name } else { 'principal' }
        dir       = $dir
        connected = [bool]$connected
    }
}

function Remove-AccountDir($dir) {
    if (-not (Test-Path $dir)) { return }
    Add-Type -AssemblyName Microsoft.VisualBasic
    [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory($dir, 'OnlyErrorDialogs', 'SendToRecycleBin')
}

function Start-Script($script, $name) {
    $arguments = @('-NoProfile', '-File', "`"$AppDir\providers\$script`"")
    if ($name) { $arguments += $name }
    Start-Process pwsh -ArgumentList $arguments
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

function Get-ProviderLogo($id) {
    $path = "$AppDir\logos\$id.svg"
    if (Test-Path $path) { Get-Content $path -Raw }
}

function Request-WidgetReload { New-Item -ItemType File -Force "$AppDir\reload" | Out-Null }

function Start-Widget {
    Start-Process conhost.exe -ArgumentList '--headless', "`"$PSHOME\pwsh.exe`"", '-NoProfile', '-File', "`"$AppDir\usage-widget.ps1`""
}

function Start-AccountManager {
    $server = "$AppDir\accounts-server.ps1"
    Start-Process conhost.exe -ArgumentList '--headless', "`"$PSHOME\pwsh.exe`"", '-NoProfile', '-File', "`"$server`""
}
