@echo off
setlocal
title ICARUS Server Companion v0.9.0.24
cd /d "%~dp0"
echo Launching ICARUS Server Companion v0.9.0.24 from "%~dp0"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0Companion.ps1" -Classic
if errorlevel 1 pause
