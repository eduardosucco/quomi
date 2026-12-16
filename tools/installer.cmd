@echo off
setlocal
chcp 65001 >nul
title Quomi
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
if not exist "%~dp0app\install.ps1" (
    echo Extraia o zip inteiro antes de rodar este arquivo.
    goto end
)
"%PWSH%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0app\install.ps1"
if not errorlevel 1 exit /b

:end
pause
exit /b
