. "$PSScriptRoot\common.ps1"

$url = 'http://localhost:8765/'
$token = [guid]::NewGuid().ToString('N')
$listener = [System.Net.HttpListener]::new()
$listener.Prefixes.Add($url)
try { $listener.Start() } catch { Start-Process $url; return }
Start-Process $url

function Get-AccountList($id) {
    if (-not (Test-Provider $id)) { return }
    & "Get-$($id)Accounts" | ForEach-Object {
        $details = if ($_.connected) { & "Get-$($id)Details" $_ } else { '' }
        [pscustomobject]@{ name = $_.name; label = $_.label; connected = $_.connected; details = $details }
    }
}

function Get-ProviderList {
    foreach ($id in $Providers.Keys) {
        [pscustomobject]@{
            id       = $id
            label    = $Providers[$id].Label
            command  = $Providers[$id].Command
            install  = $Providers[$id].Install
            logo     = Get-ProviderLogo $id
            ready    = Test-Provider $id
            warning  = $Providers[$id].Warning
            multi    = $Providers[$id].MultiAccount
            accounts = @(Get-AccountList $id)
        }
    }
}

function Send-Response($context, $body, $type, $code = 200) {
    $bytes = [Text.Encoding]::UTF8.GetBytes($body)
    $context.Response.StatusCode = $code
    $context.Response.ContentType = "$type; charset=utf-8"
    $context.Response.OutputStream.Write($bytes, 0, $bytes.Length)
    $context.Response.Close()
}

function Test-Request($request, $provider, $name) {
    $request.HttpMethod -eq 'POST' -and
        $request.Headers['X-Token'] -eq $token -and
        $name -cmatch '^[a-z0-9-]{0,20}$' -and
        (-not $provider -or $provider -in @($Providers.Keys)) -and
        $label.Length -le 30 -and $label -notmatch '\p{C}'
}

$running = $true
while ($running) {
    $context = $listener.GetContext()
    $request = $context.Request
    $path = $request.Url.AbsolutePath
    $provider = [string]$request.QueryString['provider']
    $name = [string]$request.QueryString['name']
    $label = ([string]$request.QueryString['label']).Trim()

    if ($request.HttpMethod -eq 'GET' -and $path -eq '/') {
        $theme = Get-Theme
        $css = ($theme.Keys | ForEach-Object { "--$($_.ToLower()): $($theme[$_])" }) -join '; '
        $page = (Get-Content "$PSScriptRoot\accounts.html" -Raw).Replace('__TOKEN__', $token).Replace('__THEME__', $css)
        Send-Response $context $page 'text/html'
        continue
    }
    if ($request.HttpMethod -eq 'GET' -and $path -eq '/logo.svg') {
        Send-Response $context (Get-Content "$PSScriptRoot\logo.svg" -Raw) 'image/svg+xml'
        continue
    }
    if (-not (Test-Request $request $provider $name)) {
        Send-Response $context 'Negado' 'text/plain' 403
        continue
    }
    $body, $type, $code = 'ok', 'text/plain', 200
    try {
        switch ($path) {
            '/api/list' { $body, $type = (ConvertTo-Json @(Get-ProviderList) -Depth 5), 'application/json' }
            '/api/login' { & "Connect-$($provider)Account" $name }
            '/api/logout' { & "Disconnect-$($provider)Account" $name; Request-WidgetReload }
            '/api/delete' { & "Remove-$($provider)Account" $name; Set-AccountLabel $provider $name '' }
            '/api/rename' { Set-AccountLabel $provider $name $label; Request-WidgetReload }
            '/api/appearance' {
                $appearance = @{ theme = Get-ThemeName; transparency = Get-Transparency; levels = $TransparencyLevels; themes = $Themes }
                $body, $type = (ConvertTo-Json $appearance -Depth 4), 'application/json'
            }
            '/api/theme' { Set-Theme $label; Request-AppearanceUpdate }
            '/api/transparency' { Set-Transparency $label; Request-AppearanceUpdate }
            '/api/quit' { $running = $false }
        }
    } catch {
        $body, $code = $_.Exception.Message, 500
    }
    Send-Response $context $body $type $code
}
$listener.Stop()
