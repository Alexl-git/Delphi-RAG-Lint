@echo off
rem battery.bat -- builds DLBattery.exe when its sources changed and passes every argument on. tests\battery.bat --help lists them.
rem Examples: tests\battery.bat                          the release tier
rem           tests\battery.bat run --include selftest   one area, one process
rem           tests\battery.bat build                    the tester only
rem With --no-build the DLBattery.exe that is there runs, even while another run uses it; it warns when a source is newer.
rem DL_BUILD_GATE = a PowerShell script that waits for a free compiler slot (-Exe, -Arguments, -Dir): every compile of the driver and by the driver goes through it.
setlocal
set EXE=%~dp0dltester\battery\Win64\Debug\DLBattery.exe
set BUILD=%~dp0dltester\battery\build_dlbattery.bat
if not exist "%EXE%" goto build
rem a running exe cannot be built again, and stop is asked while it runs
if /I "%~1"=="stop" goto run
for %%A in (%*) do if /I "%%~A"=="--no-build" goto run
"%EXE%" is-current >nul 2>&1
if not errorlevel 1 goto run
:build
rem beside the sources (git ignores *.log), not in TEMP: that can be the user temp folder
set LOG=%~dp0dltester\battery\build_dlbattery_%RANDOM%%RANDOM%.log
if defined DL_BUILD_GATE goto gated
call "%BUILD%" > "%LOG%" 2>&1
goto built
:gated
if not exist "%DL_BUILD_GATE%" (
  echo battery.bat: DL_BUILD_GATE names a build gate that does not exist: "%DL_BUILD_GATE%"
  exit /b 2
)
pwsh -NoProfile -File "%DL_BUILD_GATE%" -Exe cmd.exe -Arguments "/c ""%BUILD%""" -Dir "%~dp0dltester\battery" > "%LOG%" 2>&1
:built
if errorlevel 1 (
  type "%LOG%"
  echo battery.bat: DLBattery.exe did not build, or it is running now. To use the one that runs:
  echo   "%EXE%" [arguments]
  exit /b 2
)
del "%LOG%"
:run
"%EXE%" %*
exit /b %ERRORLEVEL%
