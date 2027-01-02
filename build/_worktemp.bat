@echo off
REM _worktemp.bat -- call it before the first use of %TEMP%: when TEMP is the user temp folder (or not set), TEMP and TMP point to \TEMP\dlt on the drive
REM of this checkout. Any other TEMP stays. Short names are compared, so an 8.3 form is found too. PowerShell: tools\lib\WorkTemp.ps1.
if not defined TEMP goto own
for %%I in ("%TEMP%") do set "DLWT_NOW=%%~sI"
for %%I in ("%LOCALAPPDATA%\Temp") do set "DLWT_USER=%%~sI"
if /i "%DLWT_NOW%"=="%DLWT_USER%" goto own
goto done
:own
set "TEMP=%~d0\TEMP\dlt"
set "TMP=%~d0\TEMP\dlt"
if not exist "%TEMP%" mkdir "%TEMP%"
:done
set "DLWT_NOW="
set "DLWT_USER="
exit /b 0
