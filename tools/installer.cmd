@echo off
setlocal
chcp 65001 >nul
title Quomi
set "QUOMI_SELF=%~f0"
set "PWSH=%ProgramFiles%\PowerShell\7\pwsh.exe"
where pwsh >nul 2>nul && set "PWSH=pwsh"
if "%PWSH%"=="pwsh" goto install
if exist "%PWSH%" goto install

echo O Quomi precisa do PowerShell 7.
choice /c SN /m "Instalar agora pelo winget"
if errorlevel 2 goto end
winget install --id Microsoft.PowerShell -e
if not exist "%PWSH%" goto end

:install
"%PWSH%" -NoProfile -ExecutionPolicy Bypass -Command "iex ((Get-Content -LiteralPath $env:QUOMI_SELF -Raw) -split '#QUOMI-PS1#')[-1]"

:end
pause
exit /b

#QUOMI-PS1#
$ErrorActionPreference = 'Stop'
$target = "$env:LOCALAPPDATA\Quomi"

Get-Process pwsh -ErrorAction SilentlyContinue |
    Where-Object { $_.Id -ne $PID -and $_.CommandLine -match '\\(Quomi|Kota)\\' } |
    Stop-Process -Force

$old = "$env:LOCALAPPDATA\Kota"
if (Test-Path $old) {
    foreach ($folder in 'Desktop', 'Startup') {
        Remove-Item (Join-Path ([Environment]::GetFolderPath($folder)) 'Kota.lnk') -ErrorAction SilentlyContinue
    }
    if (Test-Path "$old\size.txt") {
        New-Item -ItemType Directory -Force $target | Out-Null
        Copy-Item "$old\size.txt" $target
    }
    Remove-Item $old -Recurse -Force
    Write-Host 'Versão antiga (Kota) removida.'
}

$zip = Join-Path $env:TEMP 'quomi-payload.zip'
[IO.File]::WriteAllBytes($zip, [Convert]::FromBase64String(@'
__PAYLOAD__
'@))
Expand-Archive $zip $target -Force
Remove-Item $zip

. "$target\common.ps1"
New-QuomiShortcut 'Desktop'
$answer = Read-Host 'Iniciar o Quomi junto com o Windows? (S/N)'
Set-Startup ($answer -match '^\s*s')

Invoke-Item (Get-ShortcutPath 'Desktop')
Write-Host 'Quomi instalado. Para mudar a inicialização: botão direito > Configurações.'
