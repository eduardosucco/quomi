$Providers = [ordered]@{
    claude = @{ Label = 'Claude'; Command = 'claude'; MultiAccount = $true; Install = 'https://code.claude.com/docs/en/setup' }
    codex  = @{ Label = 'ChatGPT'; Command = 'codex'; MultiAccount = $true; Install = 'https://developers.openai.com/codex/cli' }
    gemini = @{ Label = 'Gemini'; Command = 'agy'; MultiAccount = $false; Install = 'https://antigravity.google/docs/cli/install'; Warning = 'O Quomi vai consultar a cota pelo Antigravity CLI. O Google diz que usar o Antigravity em apps de terceiros não é suportado nos planos pessoais. Continuar?' }
}
foreach ($providerId in @($Providers.Keys)) { . "$PSScriptRoot\providers\$providerId.ps1" }
$AppDir = $PSScriptRoot

function Get-CliPath($command) {
    (Get-Command $command -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
}

function Test-Provider($id) { [bool](Get-CliPath $Providers[$id].Command) }

function Get-ConnectedAccounts {
    foreach ($id in $Providers.Keys) {
        if (Test-Provider $id) { & "Get-$($id)Accounts" | Where-Object connected }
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
    'Quomi'            = @{ Dark = $true;  Bg = '#0D0F12'; Card = '#17161B'; Line = '#2A2730'; Track = '#26232C'; Text = '#F4F2F5'; Muted = '#8F8996'; Brand = '#FF6A00'; Low = '#D9F08C'; Mid = '#FF9F43'; High = '#FF5A5F'; Green = '#3DD68C'; Yellow = '#FFC53D'; Red = '#FF6369' }
    'Dracula'          = @{ Dark = $true;  Bg = '#282A36'; Card = '#21222C'; Line = '#44475A'; Track = '#44475A'; Text = '#F8F8F2'; Muted = '#9AA2D0'; Brand = '#FF79C6'; Low = '#50FA7B'; Mid = '#FFB86C'; High = '#FF5555'; Green = '#50FA7B'; Yellow = '#F1FA8C'; Red = '#FF5555' }
    'Nord'             = @{ Dark = $true;  Bg = '#2E3440'; Card = '#3B4252'; Line = '#4C566A'; Track = '#434C5E'; Text = '#ECEFF4'; Muted = '#A3ACBD'; Brand = '#88C0D0'; Low = '#A3BE8C'; Mid = '#EBCB8B'; High = '#BF616A'; Green = '#A3BE8C'; Yellow = '#EBCB8B'; Red = '#BF616A' }
    'One Dark'         = @{ Dark = $true;  Bg = '#282C34'; Card = '#21252B'; Line = '#3E4451'; Track = '#3E4451'; Text = '#DCDFE4'; Muted = '#8B929E'; Brand = '#61AFEF'; Low = '#98C379'; Mid = '#E5C07B'; High = '#E06C75'; Green = '#98C379'; Yellow = '#E5C07B'; Red = '#E06C75' }
    'Solarized Light'  = @{ Dark = $false; Bg = '#FDF6E3'; Card = '#EEE8D5'; Line = '#DDD6C1'; Track = '#E6DFCA'; Text = '#073642'; Muted = '#657B83'; Brand = '#268BD2'; Low = '#859900'; Mid = '#B58900'; High = '#DC322F'; Green = '#859900'; Yellow = '#B58900'; Red = '#DC322F' }
    'GitHub Light'     = @{ Dark = $false; Bg = '#FFFFFF'; Card = '#F6F8FA'; Line = '#D0D7DE'; Track = '#EAEEF2'; Text = '#1F2328'; Muted = '#59636E'; Brand = '#0969DA'; Low = '#1A7F37'; Mid = '#9A6700'; High = '#CF222E'; Green = '#1A7F37'; Yellow = '#9A6700'; Red = '#CF222E' }
    'Catppuccin Latte' = @{ Dark = $false; Bg = '#EFF1F5'; Card = '#E6E9EF'; Line = '#CCD0DA'; Track = '#DCE0E8'; Text = '#4C4F69'; Muted = '#6C6F85'; Brand = '#8839EF'; Low = '#40A02B'; Mid = '#DF8E1D'; High = '#D20F39'; Green = '#40A02B'; Yellow = '#DF8E1D'; Red = '#D20F39' }
}

$TransparencyLevels = 0, 25, 50, 75, 90

function Get-ThemeName {
    $path = "$AppDir\theme.txt"
    $name = if (Test-Path $path) { (Get-Content $path -Raw).Trim() }
    if ($name -and $Themes.Contains($name)) { $name } else { 'Quomi' }
}

function Get-Theme { $Themes[(Get-ThemeName)] }

function Set-Theme($name) {
    if ($Themes.Contains($name)) { Set-Content "$AppDir\theme.txt" $name }
}

function Get-Transparency {
    $path = "$AppDir\transparency.txt"
    $value = -1
    if (Test-Path $path) { [void][int]::TryParse((Get-Content $path -Raw).Trim(), [ref]$value) }
    if ($value -in $TransparencyLevels) { $value } else { 25 }
}

function Set-Transparency($value) {
    if ([int]$value -in $TransparencyLevels) { Set-Content "$AppDir\transparency.txt" ([int]$value) }
}

$Scales = [ordered]@{ 'Pequeno' = 1.0; 'Médio' = 1.3; 'Grande' = 1.6; 'Enorme' = 2.0 }
$Intervals = 5, 10, 15, 30, 60
$MinInterval = 5

function Read-Setting($name) {
    $path = "$AppDir\$name.txt"
    if (Test-Path $path) { (Get-Content $path -Raw).Trim() }
}

function Get-Scale {
    $value = 0.0
    $parsed = [double]::TryParse((Read-Setting 'size'), [Globalization.NumberStyles]::Float, [cultureinfo]::InvariantCulture, [ref]$value)
    if ($parsed -and $value -ge 0.8 -and $value -le 2.5) { $value } else { 1.0 }
}

function Save-Scale($value) {
    $scale = [Math]::Round([Math]::Min([Math]::Max([double]$value, 0.8), 2.5), 2)
    Set-Content "$AppDir\size.txt" $scale.ToString([cultureinfo]::InvariantCulture)
    $scale
}

function Get-PollMinutes {
    $value = 0
    [void][int]::TryParse((Read-Setting 'interval'), [ref]$value)
    [Math]::Max($value, $MinInterval)
}

function Get-Topmost { (Read-Setting 'topmost') -ne '0' }

function Test-Startup { try { Test-Path (Get-ShortcutPath 'Startup') } catch { $false } }

function Get-Settings {
    @{
        theme = Get-ThemeName; themes = $Themes; transparency = Get-Transparency; levels = $TransparencyLevels
        scale = Get-Scale; scales = $Scales; interval = Get-PollMinutes; intervals = $Intervals; minInterval = $MinInterval
        topmost = Get-Topmost; startup = Test-Startup
    }
}

function Set-Setting($key, $value) {
    switch ($key) {
        'theme' { Set-Theme $value }
        'transparency' { Set-Transparency $value }
        'scale' { [void](Save-Scale $value) }
        'interval' { Set-Content "$AppDir\interval.txt" ([Math]::Min([Math]::Max([int]$value, $MinInterval), 1440)) }
        'topmost' { Set-Content "$AppDir\topmost.txt" $(if ($value -eq 'true') { '1' } else { '0' }) }
        'startup' { Set-Startup ($value -eq 'true') }
        default { throw "Opção desconhecida: $key" }
    }
    New-Item -ItemType File -Force "$AppDir\settings-changed" | Out-Null
}

function Request-Refresh { New-Item -ItemType File -Force "$AppDir\refresh" | Out-Null }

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

function Start-Settings {
    $server = "$AppDir\accounts-server.ps1"
    Start-Process conhost.exe -ArgumentList '--headless', "`"$PSHOME\pwsh.exe`"", '-NoProfile', '-File', "`"$server`""
}
