@echo off
title Toast - Install

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Toast.ps1" install

echo.
pause
