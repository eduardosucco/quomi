Unicode true
Target amd64-unicode
!define UNINSTALL_KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\Quomi"

Name "Quomi"
OutFile "${OUTFILE}"
InstallDir "$LOCALAPPDATA\Quomi"
RequestExecutionLevel user
SetCompressor /SOLID lzma
ShowInstDetails nevershow
ShowUninstDetails nevershow
BrandingText "Quomi ${VERSION}"

!define MUI_ICON "${ASSETS}\quomi.ico"
!define MUI_UNICON "${ASSETS}\quomi.ico"
!include "MUI2.nsh"
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "PortugueseBR"

VIProductVersion "${VERSION}.0"
VIAddVersionKey /LANG=${LANG_PORTUGUESEBR} "ProductName" "Quomi"
VIAddVersionKey /LANG=${LANG_PORTUGUESEBR} "ProductVersion" "${VERSION}"
VIAddVersionKey /LANG=${LANG_PORTUGUESEBR} "FileVersion" "${VERSION}"
VIAddVersionKey /LANG=${LANG_PORTUGUESEBR} "FileDescription" "Instalador do Quomi"
VIAddVersionKey /LANG=${LANG_PORTUGUESEBR} "CompanyName" "Eduardo Succo"
VIAddVersionKey /LANG=${LANG_PORTUGUESEBR} "LegalCopyright" "Licença MIT"

Var Pwsh

!macro FIND_PWSH
    StrCpy $Pwsh "$PROGRAMFILES64\PowerShell\7\pwsh.exe"
    IfFileExists $Pwsh +2
    SearchPath $Pwsh "pwsh.exe"
!macroend

Function FindPwsh
    !insertmacro FIND_PWSH
FunctionEnd

Function un.FindPwsh
    !insertmacro FIND_PWSH
FunctionEnd

Section
    Call FindPwsh
    StrCmp $Pwsh "" 0 found
    MessageBox MB_YESNO|MB_ICONQUESTION "O Quomi precisa do PowerShell 7. Instalar agora pelo winget?" /SD IDNO IDYES install
    Abort "PowerShell 7 não encontrado."
install:
    ExecWait 'winget install --id Microsoft.PowerShell -e --source winget'
    Call FindPwsh
    StrCmp $Pwsh "" 0 found
    Abort "PowerShell 7 não encontrado."
found:
    SetOutPath "$INSTDIR"
    File /r "${STAGE}\*"
    WriteUninstaller "$INSTDIR\uninstall.exe"

    WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayName" "Quomi"
    WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayVersion" "${VERSION}"
    WriteRegStr HKCU "${UNINSTALL_KEY}" "Publisher" "Eduardo Succo"
    WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayIcon" "$INSTDIR\quomi.ico"
    WriteRegStr HKCU "${UNINSTALL_KEY}" "InstallLocation" "$INSTDIR"
    WriteRegStr HKCU "${UNINSTALL_KEY}" "URLInfoAbout" "https://github.com/eduardosucco/quomi"
    WriteRegStr HKCU "${UNINSTALL_KEY}" "UninstallString" '"$INSTDIR\uninstall.exe"'
    WriteRegStr HKCU "${UNINSTALL_KEY}" "QuietUninstallString" '"$INSTDIR\uninstall.exe" /S'
    WriteRegDWORD HKCU "${UNINSTALL_KEY}" "NoModify" 1
    WriteRegDWORD HKCU "${UNINSTALL_KEY}" "NoRepair" 1

    nsExec::Exec '"$Pwsh" -NoProfile -ExecutionPolicy Bypass -File "$INSTDIR\setup.ps1"'
    Pop $0
    Exec '"$SYSDIR\conhost.exe" --headless "$Pwsh" -NoProfile -File "$INSTDIR\usage-widget.ps1"'
SectionEnd

Section "Uninstall"
    Call un.FindPwsh
    StrCmp $Pwsh "" removeFiles
    nsExec::Exec '"$Pwsh" -NoProfile -ExecutionPolicy Bypass -File "$INSTDIR\setup.ps1" -Uninstall'
    Pop $0
removeFiles:
    RMDir /r "$INSTDIR"
    DeleteRegKey HKCU "${UNINSTALL_KEY}"
SectionEnd
