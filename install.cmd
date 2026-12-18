@echo off
rem Installs Staying Alive for the current user (no admin rights). See install.ps1.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" %*
echo.
pause
