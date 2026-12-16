@echo off
chcp 65001 >nul
where pwsh >nul 2>nul || (echo Instale o PowerShell 7: winget install Microsoft.PowerShell & pause & exit /b 1)
set "KOTA_DIR=%~dp0."
pwsh -NoProfile -Command "Get-ChildItem -LiteralPath $env:KOTA_DIR -Recurse -File | Unblock-File"
pwsh -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1"
pause
