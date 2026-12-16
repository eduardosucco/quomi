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

function Get-ClaudeSettings($account) {
    $path = "$($account.dir)\settings.json"
    $settings = if (Test-Path $path) { Get-Content $path -Raw | ConvertFrom-Json -AsHashtable } else { [ordered]@{} }
    $path, $settings
}

function Save-ClaudeSettings($path, $settings) {
    $settings | ConvertTo-Json -Depth 32 | Set-Content $path -Encoding utf8NoBOM
}

function Remove-ClaudeStatusline($account) {
    try { $path, $settings = Get-ClaudeSettings $account } catch { return }
    $current = $settings.statusLine.command
    if ($current -notlike '*claude-statusline.ps1*') { return }
    if ($current -match '-Previous (\S+)') {
        $settings.statusLine.command = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Matches[1]))
    } else {
        $settings.Remove('statusLine')
    }
    Save-ClaudeSettings $path $settings
}

function Get-ClaudeLimit($label, $percent, $resetsAt) {
    if ($resetsAt -and $resetsAt -le [DateTimeOffset]::Now) { $percent, $resetsAt = 0, $null }
    @{ Label = $label; Percent = [double]$percent; ResetsAt = $resetsAt }
}

function Invoke-ClaudeUsageRequest($account) {
    $credentials = Get-Content "$($account.dir)\.credentials.json" -Raw | ConvertFrom-Json
    $headers = @{
        Authorization    = "Bearer $($credentials.claudeAiOauth.accessToken)"
        'anthropic-beta' = 'oauth-2025-04-20'
    }
    Invoke-RestMethod 'https://api.anthropic.com/api/oauth/usage' -Headers $headers -UserAgent 'Quomi' -TimeoutSec 10
}

function Update-ClaudeSession($account) {
    $prefix = if ($account.name) { "set `"CLAUDE_CONFIG_DIR=$($account.dir)`"&& " } else { '' }
    cmd /c "${prefix}claude auth status --json" | Out-Null
}

function Get-ClaudeUsage($account) {
    $usage = $null
    foreach ($attempt in 1, 2) {
        try {
            $usage = Invoke-ClaudeUsageRequest $account
            break
        } catch {
            $status = [int]$_.Exception.Response.StatusCode
            if ($status -eq 401 -and $attempt -eq 1) { Update-ClaudeSession $account; continue }
            switch ($status) {
                401 { throw 'Sessão expirada: use Reconectar em Gerenciar contas' }
                429 { throw 'Muitas consultas, aguardando' }
                default { throw }
            }
        }
    }
    foreach ($window in @{ Label = '5h'; Data = $usage.five_hour }, @{ Label = '7d'; Data = $usage.seven_day }) {
        if ($null -eq $window.Data) { continue }
        Get-ClaudeLimit $window.Label $window.Data.utilization $(if ($window.Data.resets_at) { [DateTimeOffset]$window.Data.resets_at })
    }
}
