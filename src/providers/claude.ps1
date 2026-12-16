function Get-ClaudeConfigDir($name) {
    if ($name) { "$env:USERPROFILE\.claude-$name" } else { "$env:USERPROFILE\.claude" }
}

function Get-ClaudeAccounts {
    foreach ($name in Get-AccountNames '.claude' '.claude.json', '.credentials.json') {
        $dir = Get-ClaudeConfigDir $name
        New-Account 'claude' $name $dir (Test-Path "$dir\.credentials.json")
    }
}

function Get-ClaudeDetails($account) {
    try {
        $root = if ($account.name) { $account.dir } else { $env:USERPROFILE }
        $config = Get-Content "$root\.claude.json" -Raw | ConvertFrom-Json -AsHashtable
        $credentials = Get-Content "$($account.dir)\.credentials.json" -Raw | ConvertFrom-Json
        "$($config.oauthAccount.emailAddress) · $($credentials.claudeAiOauth.subscriptionType)"
    } catch { '' }
}

function Connect-ClaudeAccount($name) { Start-Script 'claude-connect.ps1' $name }

function Disconnect-ClaudeAccount($name) {
    if ($name) { $env:CLAUDE_CONFIG_DIR = Get-ClaudeConfigDir $name }
    try { claude auth logout | Out-Null } finally { Remove-Item Env:CLAUDE_CONFIG_DIR -ErrorAction SilentlyContinue }
}

function Remove-ClaudeAccount($name) {
    $dir = Get-ClaudeConfigDir $name
    if ($name -and -not (Test-Path "$dir\.credentials.json")) { Remove-AccountDir $dir }
}

function Get-ClaudeUsage($account) {
    $credentials = Get-Content "$($account.dir)\.credentials.json" -Raw | ConvertFrom-Json
    $headers = @{
        Authorization    = "Bearer $($credentials.claudeAiOauth.accessToken)"
        'anthropic-beta' = 'oauth-2025-04-20'
    }
    try {
        $usage = Invoke-RestMethod 'https://api.anthropic.com/api/oauth/usage' -Headers $headers -UserAgent 'claude-code/2.1.337' -TimeoutSec 10
    } catch {
        switch ([int]$_.Exception.Response.StatusCode) {
            401 { throw 'Sessão expirada: abra o Claude Code' }
            429 { throw 'Muitas consultas, aguardando' }
            default { throw }
        }
    }
    foreach ($window in @{ Label = '5h'; Data = $usage.five_hour }, @{ Label = '7d'; Data = $usage.seven_day }) {
        if ($null -eq $window.Data) { continue }
        @{
            Label    = $window.Label
            Percent  = [double]$window.Data.utilization
            ResetsAt = if ($window.Data.resets_at) { [DateTimeOffset]$window.Data.resets_at }
        }
    }
}
