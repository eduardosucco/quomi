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

function Install-ClaudeStatusline($account) {
    try { $path, $settings = Get-ClaudeSettings $account } catch { return }
    $current = $settings.statusLine.command
    if ($current -like '*claude-statusline.ps1*') { return }
    $command = "pwsh -NoProfile -File `"$($AppDir -replace '\\', '/')/providers/claude-statusline.ps1`""
    if ($current) { $command += ' -Previous ' + [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($current)) }
    $settings.statusLine = [ordered]@{ type = 'command'; command = $command }
    Save-ClaudeSettings $path $settings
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

function ConvertTo-ResetTime($value) {
    if ($null -eq $value -or $value -eq '') { return }
    if ($value -is [string] -and $value -notmatch '^\d+$') { return [DateTimeOffset]$value }
    [DateTimeOffset]::FromUnixTimeSeconds([long]$value)
}

function Get-ClaudeLimit($label, $percent, $resetsAt) {
    if ($resetsAt -and $resetsAt -le [DateTimeOffset]::Now) { $percent, $resetsAt = 0, $null }
    @{ Label = $label; Percent = [double]$percent; ResetsAt = $resetsAt }
}

function Get-ClaudeStatuslineUsage($account) {
    $file = "$($account.dir)\quomi-usage.json"
    if (-not (Test-Path $file)) { throw 'Use o Claude Code para ver a cota. No plano Team: Configurações > Leitura direta' }
    $limits = Get-Content $file -Raw | ConvertFrom-Json
    foreach ($window in @{ Label = '5h'; Data = $limits.five_hour }, @{ Label = '7d'; Data = $limits.seven_day }) {
        if ($null -eq $window.Data) { continue }
        Get-ClaudeLimit $window.Label $window.Data.used_percentage (ConvertTo-ResetTime $window.Data.resets_at)
    }
}

function Get-ClaudeDirectUsage($account) {
    $credentials = Get-Content "$($account.dir)\.credentials.json" -Raw | ConvertFrom-Json
    $headers = @{
        Authorization    = "Bearer $($credentials.claudeAiOauth.accessToken)"
        'anthropic-beta' = 'oauth-2025-04-20'
    }
    try {
        $usage = Invoke-RestMethod 'https://api.anthropic.com/api/oauth/usage' -Headers $headers -UserAgent 'Quomi' -TimeoutSec 10
    } catch {
        switch ([int]$_.Exception.Response.StatusCode) {
            401 { throw 'Sessão expirada: abra o Claude Code' }
            429 { throw 'Muitas consultas, aguardando' }
            default { throw }
        }
    }
    foreach ($window in @{ Label = '5h'; Data = $usage.five_hour }, @{ Label = '7d'; Data = $usage.seven_day }) {
        if ($null -eq $window.Data) { continue }
        Get-ClaudeLimit $window.Label $window.Data.utilization (ConvertTo-ResetTime $window.Data.resets_at)
    }
}

function Get-ClaudeUsage($account) {
    if (Test-Option 'claude-direct') { Get-ClaudeDirectUsage $account } else { Get-ClaudeStatuslineUsage $account }
}
