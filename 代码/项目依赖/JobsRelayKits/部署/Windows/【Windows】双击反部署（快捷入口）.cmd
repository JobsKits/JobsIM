@echo off
setlocal DisableDelayedExpansion
set "engine=%ProgramFiles%\PowerShell\7\pwsh.exe"
if defined ProgramW6432 if exist "%ProgramW6432%\PowerShell\7\pwsh.exe" set "engine=%ProgramW6432%\PowerShell\7\pwsh.exe"
if not exist "%engine%" goto missing
set "target=%~dp0Undeploy.ps1\Undeploy.ps1"
if not exist "%target%" goto missing
"%engine%" -NoLogo -NoProfile -File "%target%" %*
set "result=%errorlevel%"
if "%~1"=="" if not "%result%"=="0" pause
endlocal & exit /b %result%
:missing
echo Missing PowerShell 7 or Undeploy.ps1. 1>&2
exit /b 1
