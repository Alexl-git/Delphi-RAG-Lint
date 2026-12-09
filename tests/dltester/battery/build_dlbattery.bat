@echo off
rem build_dlbattery.bat -- dcc64 Win64 Debug build of DLBattery.exe and DLBatteryTests.exe (no engine units).
rem Usage: build_dlbattery.bat [tests]   (no argument = the driver only)
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /d "%~dp0"
if not exist "Win64\Debug\dcu" mkdir "Win64\Debug\dcu"
set NS=-NSSystem;Winapi;System.Win;Xml;Data
set DLT=..\common
if /I "%1"=="tests" goto tests
dcc64 -B -CC -DDEBUG -$D+ -$L+ -VN %NS% -U"%DLT%" -E"Win64\Debug" -N0"Win64\Debug\dcu" DLBattery.dpr
echo BUILD_EXITCODE=%ERRORLEVEL%
goto :eof
:tests
cd tests
dcc64 -B -CC -DDEBUG -$D+ -$L+ -VN %NS% -U"..;..\%DLT%" -E"..\Win64\Debug" -N0"..\Win64\Debug\dcu" DLBatteryTests.dpr
echo BUILD_EXITCODE=%ERRORLEVEL%
