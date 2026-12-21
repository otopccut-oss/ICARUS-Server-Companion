@echo off
setlocal
cd /d "%~dp0"
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
set /a FAILURES=0
for %%T in (Test-Core.ps1 Test-Network.ps1 Test-Transfer.ps1 Test-Performance.ps1 Test-CpuUi.ps1 Test-Readiness.ps1 Test-Dashboard.ps1 Test-ModernShell.ps1 Test-Automation.ps1 Test-Admin.ps1 Test-Updater.ps1 Test-Session.ps1 Test-Quality.ps1 Test-Accessibility.ps1 Test-EasyMode.ps1 Test-Intelligence.ps1 Test-ModCentre.ps1 Test-Startup.ps1 Test-LocalModArchive.ps1 Test-ModProfile.ps1 Test-SimpleMods.ps1 Test-HelpCoverage.ps1 Test-GameCatalog.ps1 Test-ServerMaintenance.ps1 Test-Valheim.ps1 Test-Windrose.ps1 Test-Fleet.ps1 Test-Minecraft.ps1 Test-Bedrock.ps1) do call :run %%T
echo.
echo Failed suites: %FAILURES%
if not "%FAILURES%"=="0" echo Do not release until failures are investigated.
pause
if not "%FAILURES%"=="0" exit /b 1
exit /b 0
:run
echo.
echo ===== %~1 =====
"%PS%" -NoLogo -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0%~1"
if errorlevel 1 (
  set /a FAILURES+=1
  echo FAILED: %~1
) else (
  echo PASSED: %~1
)
exit /b 0
