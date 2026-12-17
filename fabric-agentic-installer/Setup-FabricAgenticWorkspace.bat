@echo off
title Fabric Agentic Workspace Setup v0.10.0
echo.
echo  ===============================================
echo   Fabric Agentic Workspace -- One-click Setup v0.10.0
echo  ===============================================
echo.
:: -ExecutionPolicy Bypass applies to this one process only: the downloaded, unsigned setup script
:: carries the Mark of the Web, which RemoteSigned would refuse, and its marking is never removed.
:: Machine, user and Group Policy settings are not changed (a Group Policy setting still wins).
:: Everything setup runs afterwards is a local file it wrote, started with -ExecutionPolicy RemoteSigned.
:: Once the window closes, the override is gone. The .ps1 script is fully readable and open source.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Setup-FabricAgenticWorkspace.ps1"
set "SETUP_EXIT=%ERRORLEVEL%"
echo.
:: A window that only shows the banner used to look like a finished setup.
if not "%SETUP_EXIT%"=="0" echo  Setup did NOT complete: exit code %SETUP_EXIT%.
if not "%SETUP_EXIT%"=="0" echo  If no setup text appeared above, Windows PowerShell could not be started from this window
if not "%SETUP_EXIT%"=="0" echo  and nothing was installed or changed.
if not "%SETUP_EXIT%"=="0" echo.
pause
exit /b %SETUP_EXIT%
