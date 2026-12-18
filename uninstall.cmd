@echo off
rem Removes Staying Alive and puts the power settings back. See uninstall.ps1.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0uninstall.ps1" %*
echo.
pause
