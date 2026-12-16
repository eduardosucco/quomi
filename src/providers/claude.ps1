$ClaudeProviderDir = $PSScriptRoot

function Get-ClaudeConfigDir($name) {
    if ($name) { "$env:USERPROFILE\.claude-$name" } else { "$env:USERPROFILE\.claude" }
}

function Get-ClaudeAccounts {
    $extra = Get-ChildItem $env:USERPROFILE -Directory -Force -Filter '.claude-*' |
        Where-Object { (Test-Path "$($_.FullName)\.claude.json") -or (Test-Path "$($_.FullName)\.credentials.json") } |
        ForEach-Object { $_.Name -replace '^\.claude-' } |
        Where-Object { $_ -cmatch '^[a-z0-9-]{1,20}$' }
    foreach ($name in @('') + @($extra)) {
        $dir = Get-ClaudeConfigDir $name
        [pscustomobject]@{
            provider  = 'claude'
            name      = $name
            label     = if ($name) { $name } else { 'principal' }
            dir       = $dir
            connected = Test-Path "$dir\.credentials.json"
        }
    }
}

function Invoke-ClaudeAuth($name, $action) {
    if ($name) { $env:CLAUDE_CONFIG_DIR = Get-ClaudeConfigDir $name }
    try { claude auth $action } finally { Remove-Item Env:CLAUDE_CONFIG_DIR -ErrorAction SilentlyContinue }
}

function Get-ClaudeDetails($account) {
    try {
        $status = Invoke-ClaudeAuth $account.name 'status' | Out-String | ConvertFrom-Json
        "$($status.email) · $($status.subscriptionType)"
    } catch { '' }
}

function Connect-ClaudeAccount($name) {
    $arguments = @('-NoProfile', '-File', "`"$ClaudeProviderDir\claude-connect.ps1`"")
    if ($name) { $arguments += $name }
    Start-Process pwsh -ArgumentList $arguments
}

function Disconnect-ClaudeAccount($name) { Invoke-ClaudeAuth $name 'logout' | Out-Null }

function Remove-ClaudeAccount($name) {
    $dir = Get-ClaudeConfigDir $name
    if (-not $name -or -not (Test-Path $dir) -or (Test-Path "$dir\.credentials.json")) { return }
    Add-Type -AssemblyName Microsoft.VisualBasic
    [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory($dir, 'OnlyErrorDialogs', 'SendToRecycleBin')
}

function New-ClaudeUsageRequest($account) {
    $credentials = Get-Content "$($account.dir)\.credentials.json" -Raw -ErrorAction Stop | ConvertFrom-Json
    $token = $credentials.claudeAiOauth.accessToken
    if (-not $token) { throw 'sem token' }
    $request = [System.Net.Http.HttpRequestMessage]::new('Get', 'https://api.anthropic.com/api/oauth/usage')
    $request.Headers.Add('Authorization', "Bearer $token")
    $request.Headers.Add('anthropic-beta', 'oauth-2025-04-20')
    $request.Headers.Add('User-Agent', 'claude-code/2.1.337')
    $request
}

function ConvertFrom-ClaudeUsage($usage) {
    @{ '5h' = ConvertFrom-ClaudeWindow $usage.five_hour; '7d' = ConvertFrom-ClaudeWindow $usage.seven_day }
}

function ConvertFrom-ClaudeWindow($data) {
    if ($null -eq $data) { return $null }
    @{
        Percent  = [double]$data.utilization
        ResetsAt = if ($data.resets_at) { [DateTimeOffset]$data.resets_at }
    }
}
