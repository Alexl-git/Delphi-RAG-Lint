@echo off
rem battery.bat -- builds DLBattery.exe (a few seconds) and passes every argument on. tests\battery.bat --help lists them.
rem Examples: tests\battery.bat                          the release tier
rem           tests\battery.bat run --include selftest   one area, one process
rem           tests\battery.bat build                    the tester only
setlocal
set LOG=%TEMP%\build_dlbattery_%RANDOM%%RANDOM%.log
call "%~dp0dltester\battery\build_dlbattery.bat" > "%LOG%" 2>&1
if errorlevel 1 (
  type "%LOG%"
  echo battery.bat: DLBattery.exe did not build, or it is running now. To use the one that runs:
  echo   "%~dp0dltester\battery\Win64\Debug\DLBattery.exe" [arguments]
  exit /b 2
)
del "%LOG%"
"%~dp0dltester\battery\Win64\Debug\DLBattery.exe" %*
exit /b %ERRORLEVEL%
