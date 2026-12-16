@echo off
setlocal
chcp 65001 >nul
title Kota
set "KOTA_SELF=%~f0"
set "PWSH=%ProgramFiles%\PowerShell\7\pwsh.exe"
where pwsh >nul 2>nul && set "PWSH=pwsh"
if "%PWSH%"=="pwsh" goto install
if exist "%PWSH%" goto install

echo O Kota precisa do PowerShell 7.
choice /c SN /m "Instalar agora pelo winget"
if errorlevel 2 goto end
winget install --id Microsoft.PowerShell -e
if not exist "%PWSH%" goto end

:install
"%PWSH%" -NoProfile -ExecutionPolicy Bypass -Command "iex ((Get-Content -LiteralPath $env:KOTA_SELF -Raw) -split '#KOTA-PS1#')[-1]"

:end
pause
exit /b

#KOTA-PS1#
$ErrorActionPreference = 'Stop'
$target = "$env:LOCALAPPDATA\Kota"

Get-Process pwsh -ErrorAction SilentlyContinue |
    Where-Object { $_.Id -ne $PID -and $_.CommandLine -like '*\Kota\*' } |
    Stop-Process -Force

$zip = Join-Path $env:TEMP 'kota-payload.zip'
[IO.File]::WriteAllBytes($zip, [Convert]::FromBase64String(@'
__PAYLOAD__
'@))
Expand-Archive $zip $target -Force
Remove-Item $zip

$shell = New-Object -ComObject WScript.Shell
foreach ($folder in 'Desktop', 'Startup') {
    $shortcut = $shell.CreateShortcut((Join-Path ([Environment]::GetFolderPath($folder)) 'Kota.lnk'))
    $shortcut.TargetPath = 'conhost.exe'
    $shortcut.Arguments = "--headless `"$PSHOME\pwsh.exe`" -NoProfile -File `"$target\usage-widget.ps1`""
    $shortcut.IconLocation = "$target\kota.ico"
    $shortcut.Save()
}

Invoke-Item (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Kota.lnk')
Write-Host 'Kota instalado. Ele inicia junto com o Windows.'
