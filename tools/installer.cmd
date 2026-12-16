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
"%PWSH%" -NoProfile -ExecutionPolicy Bypass -Command "$s = Get-Content -LiteralPath $env:QUOMI_SELF -Raw; iex (($s -split '#QUOMI-PS1#')[-1] -split '#QUOMI-FILES#')[0]"
if not errorlevel 1 exit /b

:end
pause
exit /b

#QUOMI-PS1#
$ErrorActionPreference = 'Stop'
$target = "$env:LOCALAPPDATA\Quomi"

Get-Process pwsh -ErrorAction SilentlyContinue |
    Where-Object { $_.Id -ne $PID -and $_.CommandLine -match '\\(Quomi|Kota)\\' } |
    Stop-Process -Force

Remove-Item "$target\uninstall.exe" -ErrorAction SilentlyContinue
Remove-Item 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Quomi' -Recurse -ErrorAction SilentlyContinue

$archive = ((Get-Content -LiteralPath $env:QUOMI_SELF -Raw) -split ('#QUOMI-' + 'FILES#'))[-1]
foreach ($entry in $archive -split ('(?m)^#QUOMI-' + 'FILE# ')) {
    if (-not $entry.Trim()) { continue }
    $name, $content = $entry -split '\r?\n', 2
    $path = Join-Path $target $name.Trim()
    New-Item -ItemType Directory -Force (Split-Path $path) | Out-Null
    if ($path.EndsWith('.b64')) {
        [IO.File]::WriteAllBytes($path.Substring(0, $path.Length - 4), [Convert]::FromBase64String($content))
    } else {
        [IO.File]::WriteAllText($path, $content)
    }
}

& "$target\setup.ps1"
. "$target\common.ps1"
Invoke-Item (Get-ShortcutPath 'Desktop')
Write-Host 'Quomi instalado. Opções: botão direito no widget > Configurações.'
#QUOMI-FILES#
