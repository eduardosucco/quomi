param([string]$Name)
. "$PSScriptRoot\..\common.ps1"

if ($Name) { $env:CLAUDE_CONFIG_DIR = Get-ClaudeConfigDir $Name }
$env:BROWSER = 'where.exe'
$env:CLAUDE_CODE_FULL_SIGN_IN_LINK = '1'

Write-Host 'Quomi: entre na conta pela janela anônima e cole o código aqui.'
$opened = $false
claude auth login | ForEach-Object {
    $_
    if (-not $opened -and $_ -match 'https://[^\s\x1b\x07]+') {
        Open-PrivateWindow $Matches[0]
        $opened = $true
    }
}
