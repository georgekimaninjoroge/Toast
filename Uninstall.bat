@echo off
title Toast - Uninstall

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Toast.ps1" uninstall

echo.
pause
