function Get-GeminiAccounts {
    agy login --status *> $null
    New-Account 'gemini' '' "$env:USERPROFILE\.gemini" ($LASTEXITCODE -eq 0)
}

function Get-GeminiDetails($account) {
    $status = agy login --status 2>&1 | Out-String
    if ($status -match '[\w.+-]+@[\w-]+(\.[\w-]+)+') { $Matches[0] } else { 'Conta do Antigravity CLI' }
}

function Connect-GeminiAccount($name) { Start-Script 'gemini-connect.ps1' }

function Disconnect-GeminiAccount($name) { agy logout | Out-Null }

function Remove-GeminiAccount($name) { }

function Find-GeminiQuota($node, $label) {
    if ($node -is [Collections.IDictionary]) {
        $title = $node.display_name ?? $node.displayName ?? $node.model_group ?? $node.name ?? $node.model_id ?? $label
        if ($node.Contains('remaining_fraction')) {
            @{
                Label    = "$title"
                Percent  = 100 * (1 - [double]$node.remaining_fraction)
                ResetsAt = if ($node.reset_time) { [DateTimeOffset]$node.reset_time }
            }
        }
        foreach ($key in $node.Keys) { Find-GeminiQuota $node[$key] $key }
    } elseif ($node -is [Collections.IList]) {
        foreach ($item in $node) { Find-GeminiQuota $item $label }
    }
}

function Get-GeminiUsage($account) {
    $output = agy usage --json 2>&1 | Out-String
    if ($output -match 'sign in') { throw 'Sessão expirada: use Reconectar em Gerenciar contas' }
    $limits = @(Find-GeminiQuota ($output | ConvertFrom-Json -AsHashtable) 'cota')
    if (-not $limits) {
        Set-Content "$AppDir\gemini-usage.json" $output
        throw 'Formato de cota ainda não reconhecido'
    }
    $limits
}
