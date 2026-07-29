@echo off
setlocal
title Windows Update Service Repair
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Repair-WindowsUpdateServices.ps1" -Pause
endlocal
