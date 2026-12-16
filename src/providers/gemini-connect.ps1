. "$PSScriptRoot\..\common.ps1"

Write-Host 'Quomi: o navegador vai abrir na página de login do Google.'
Write-Host 'Escolha a conta que quer usar no Gemini e autorize.'
Write-Host ''
agy login
if ($LASTEXITCODE -eq 0) { Request-WidgetReload; Write-Host 'Conta conectada. Esta janela fecha sozinha.' } else { Write-Host 'O login não terminou. Tente de novo pelo Gerenciar contas.' }
Start-Sleep -Seconds 5
