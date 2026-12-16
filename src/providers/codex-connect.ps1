param([string]$Name)
. "$PSScriptRoot\..\common.ps1"

$server = Start-CodexServer $Name
try {
    Send-CodexMessage $server @{ id = 2; method = 'account/login/start'; params = @{ type = 'chatgpt' } }
    $login = (Receive-CodexMessage $server 2).result
    Open-PrivateWindow $login.authUrl
    Write-Host 'Quomi: entre na conta pela janela anônima. Esta janela fecha o login sozinha.'
    $result = (Receive-CodexMessage $server -method 'account/login/completed' -seconds 300).params
    if ($result.success) { Request-WidgetReload; Write-Host 'Conta conectada.' } else { Write-Host "Falha no login: $($result.error)" }
} catch {
    Write-Host "Falha no login: $($_.Exception.Message)"
} finally {
    $server.Kill($true)
}
Read-Host 'Pressione Enter para fechar'
