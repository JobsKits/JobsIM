@echo off
setlocal DisableDelayedExpansion
set "shortcut_engine="
if defined ProgramW6432 if exist "%ProgramW6432%\PowerShell\7\pwsh.exe" set "shortcut_engine=%ProgramW6432%\PowerShell\7\pwsh.exe"
if not defined shortcut_engine if exist "%ProgramFiles%\PowerShell\7\pwsh.exe" set "shortcut_engine=%ProgramFiles%\PowerShell\7\pwsh.exe"
if not defined shortcut_engine for %%P in (pwsh.exe) do set "shortcut_engine=%%~$PATH:P"
if not defined shortcut_engine goto shortcut_host_missing
set "shortcut_target="
set "shortcut_count=0"
for /d %%D in ("%~dp0*.ps1") do (
  if exist "%%~fD\deployment.entry" if not exist "%%~fD\undeployment.entry" if exist "%%~fD\%%~nxD" if not exist "%%~fD\%%~nxD\" (
    set /a shortcut_count+=1 >nul
    set "shortcut_target=%%~fD\%%~nxD"
  )
)
if not "%shortcut_count%"=="1" goto shortcut_missing
"%shortcut_engine%" -NoLogo -NoProfile -File "%shortcut_target%" reset-database %*
set "shortcut_result=%errorlevel%"
if "%~1"=="" if not "%shortcut_result%"=="0" pause
endlocal & exit /b %shortcut_result%
:shortcut_missing
>&2 echo Expected exactly one matching PowerShell implementation package.
if "%~1"=="" pause
endlocal & exit /b 2
:shortcut_host_missing
>&2 echo PowerShell 7.4 or later is required.
if "%~1"=="" pause
endlocal & exit /b 2
