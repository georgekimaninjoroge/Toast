@echo off
title Toast - Test

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Toast.ps1" test

echo.
pause
