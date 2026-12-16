function Get-CodexHome($name) {
    Join-Path $env:USERPROFILE $(if ($name) { ".codex-$name" } else { '.codex' })
}

function Get-CodexAccounts {
    foreach ($name in Get-AccountNames '.codex' 'auth.json', '.quomi') {
        $dir = Get-CodexHome $name
        New-Account 'codex' $name $dir (Test-Path "$dir\auth.json")
    }
}

function Get-CodexDetails($account) {
    try {
        $auth = Get-Content "$($account.dir)\auth.json" -Raw | ConvertFrom-Json
        $payload = $auth.tokens.id_token.Split('.')[1].Replace('-', '+').Replace('_', '/')
        $payload += '=' * ((4 - $payload.Length % 4) % 4)
        $claims = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($payload)) | ConvertFrom-Json
        "$($claims.email) · $($claims.'https://api.openai.com/auth'.chatgpt_plan_type)"
    } catch { '' }
}

function Send-CodexMessage($server, $message) {
    $server.StandardInput.WriteLine(($message | ConvertTo-Json -Compress -Depth 6))
    $server.StandardInput.Flush()
}

function Receive-CodexMessage($server, $id, $method, $seconds = 20) {
    $deadline = (Get-Date).AddSeconds($seconds)
    while ($true) {
        $read = $server.StandardOutput.ReadLineAsync()
        $left = [Math]::Max(0, [int]($deadline - (Get-Date)).TotalMilliseconds)
        if (-not $read.Wait($left) -or $null -eq $read.Result) { throw 'O Codex não respondeu' }
        $message = $read.Result | ConvertFrom-Json
        if (($id -and $message.id -eq $id) -or ($method -and $message.method -eq $method)) {
            if ($message.error) { throw $message.error.message }
            return $message
        }
    }
}

function Start-CodexServer($name) {
    $home_ = Get-CodexHome $name
    New-Item -ItemType Directory -Force $home_ | Out-Null
    $info = [Diagnostics.ProcessStartInfo]::new((Get-CliPath 'codex'), 'app-server')
    $info.RedirectStandardInput = $true
    $info.RedirectStandardOutput = $true
    $info.StandardInputEncoding = [Text.UTF8Encoding]::new($false)
    $info.CreateNoWindow = $true
    $info.Environment['CODEX_HOME'] = $home_
    $server = [Diagnostics.Process]::Start($info)
    try {
        Send-CodexMessage $server @{ id = 1; method = 'initialize'; params = @{ clientInfo = @{ name = 'quomi'; version = '0.3.0' } } }
        Receive-CodexMessage $server 1 | Out-Null
        Send-CodexMessage $server @{ method = 'initialized' }
    } catch { throw 'O Codex não iniciou' }
    $server
}

function Invoke-CodexRequest($name, $method) {
    $server = Start-CodexServer $name
    try {
        Send-CodexMessage $server @{ id = 2; method = $method }
        (Receive-CodexMessage $server 2).result
    } finally { $server.Kill($true) }
}

function Connect-CodexAccount($name) {
    $dir = Get-CodexHome $name
    New-Item -ItemType Directory -Force $dir | Out-Null
    if ($name) { New-Item -ItemType File -Force "$dir\.quomi" | Out-Null }
    Start-Script 'codex-connect.ps1' $name
}

function Disconnect-CodexAccount($name) { Invoke-CodexRequest $name 'account/logout' | Out-Null }

function Remove-CodexAccount($name) {
    $dir = Get-CodexHome $name
    if ($name -and -not (Test-Path "$dir\auth.json")) { Remove-AccountDir $dir }
}

function Get-CodexUsage($account) {
    $limits = (Invoke-CodexRequest $account.name 'account/rateLimits/read').rateLimits
    foreach ($window in $limits.primary, $limits.secondary) {
        if ($null -eq $window) { continue }
        $minutes = $window.windowDurationMins
        @{
            Label    = if ($minutes -ge 1440) { "$([Math]::Round($minutes / 1440))d" } else { "$([Math]::Round($minutes / 60))h" }
            Percent  = [double]$window.usedPercent
            ResetsAt = if ($window.resetsAt) { [DateTimeOffset]::FromUnixTimeSeconds($window.resetsAt) }
        }
    }
}
