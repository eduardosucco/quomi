. "$PSScriptRoot\..\common.ps1"

Write-Host 'Quomi: entre na conta pela janela anônima e cole o código aqui.'
$opened = $false
agy login --no-browser | ForEach-Object {
    $_
    if (-not $opened -and $_ -match 'https://[^\s\x1b\x07]+') {
        Open-PrivateWindow $Matches[0]
        $opened = $true
    }
}
