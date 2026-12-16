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

$Themes = [ordered]@{
    'Quomi'            = @{ Bg = '#0D0F12'; Card = '#17161B'; Line = '#2A2730'; Text = '#FFFFFF'; Muted = '#8F8996'; Brand = '#FF6A00'; Low = '#D9F08C'; Mid = '#FF7A59'; High = '#E5484D'; Green = '#3DD68C'; Yellow = '#FFC53D'; Red = '#FF6369' }
    'Dracula'          = @{ Bg = '#282A36'; Card = '#343746'; Line = '#44475A'; Text = '#F8F8F2'; Muted = '#6272A4'; Brand = '#BD93F9'; Low = '#50FA7B'; Mid = '#FFB86C'; High = '#FF5555'; Green = '#50FA7B'; Yellow = '#F1FA8C'; Red = '#FF5555' }
    'Nord'             = @{ Bg = '#2E3440'; Card = '#3B4252'; Line = '#434C5E'; Text = '#ECEFF4'; Muted = '#7B88A1'; Brand = '#88C0D0'; Low = '#A3BE8C'; Mid = '#D08770'; High = '#BF616A'; Green = '#A3BE8C'; Yellow = '#EBCB8B'; Red = '#BF616A' }
    'One Dark'         = @{ Bg = '#282C34'; Card = '#2C313A'; Line = '#3E4451'; Text = '#ABB2BF'; Muted = '#5C6370'; Brand = '#61AFEF'; Low = '#98C379'; Mid = '#D19A66'; High = '#E06C75'; Green = '#98C379'; Yellow = '#E5C07B'; Red = '#E06C75' }
    'Solarized Light'  = @{ Bg = '#FDF6E3'; Card = '#EEE8D5'; Line = '#DDD6C1'; Text = '#073642'; Muted = '#839496'; Brand = '#268BD2'; Low = '#859900'; Mid = '#CB4B16'; High = '#DC322F'; Green = '#859900'; Yellow = '#B58900'; Red = '#DC322F' }
    'GitHub Light'     = @{ Bg = '#FFFFFF'; Card = '#F6F8FA'; Line = '#D0D7DE'; Text = '#1F2328'; Muted = '#656D76'; Brand = '#0969DA'; Low = '#1A7F37'; Mid = '#BC4C00'; High = '#CF222E'; Green = '#1A7F37'; Yellow = '#9A6700'; Red = '#CF222E' }
    'Catppuccin Latte' = @{ Bg = '#EFF1F5'; Card = '#E6E9EF'; Line = '#CCD0DA'; Text = '#4C4F69'; Muted = '#8C8FA1'; Brand = '#8839EF'; Low = '#40A02B'; Mid = '#FE640B'; High = '#D20F39'; Green = '#40A02B'; Yellow = '#DF8E1D'; Red = '#D20F39' }
}

function Get-ThemeName {
    $path = "$AppDir\theme.txt"
    $name = if (Test-Path $path) { (Get-Content $path -Raw).Trim() }
    if ($name -and $Themes.Contains($name)) { $name } else { 'Quomi' }
}

function Get-Theme { $Themes[(Get-ThemeName)] }

function Set-Theme($name) { Set-Content "$AppDir\theme.txt" $name }

function Get-AccountLabels {
    $path = "$AppDir\labels.json"
    if (Test-Path $path) { Get-Content $path -Raw | ConvertFrom-Json -AsHashtable } else { @{} }
}

function Set-AccountLabel($provider, $name, $label) {
    $labels = Get-AccountLabels
    if ($label) { $labels["$provider/$name"] = $label } else { $labels.Remove("$provider/$name") }
    $labels | ConvertTo-Json | Set-Content "$AppDir\labels.json" -Encoding utf8NoBOM
}

function New-Account($provider, $name, $dir, $connected) {
    $custom = (Get-AccountLabels)["$provider/$name"]
    [pscustomobject]@{
        provider  = $provider
        name      = $name
        label     = if ($custom) { $custom } elseif ($name) { $name } else { 'principal' }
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
