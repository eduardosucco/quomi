param([string]$Name)
. "$PSScriptRoot\..\common.ps1"

if ($Name) { $env:CLAUDE_CONFIG_DIR = Get-ClaudeConfigDir $Name }

Write-Host 'Quomi: o navegador vai abrir na página do Claude.'
Write-Host 'Se ele já estiver logado em outra conta, troque para a conta que quer adicionar antes de autorizar.'
Write-Host ''
claude auth login
if ($LASTEXITCODE -eq 0) { Request-WidgetReload; Write-Host 'Conta conectada. Esta janela fecha sozinha.' } else { Write-Host 'O login não terminou. Tente de novo pelo Gerenciar contas.' }
Start-Sleep -Seconds 5
