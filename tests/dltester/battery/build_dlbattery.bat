@echo off
rem build_dlbattery.bat -- dcc64 Win64 Debug build of DLBattery.exe, the test driver. Needs only RAD Studio: the first step in a fresh clone.
rem Next step: Win64\Debug\DLBattery.exe build   (the tester). Exit code 0 = built.
setlocal
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /d "%~dp0"
if not exist "Win64\Debug\dcu" mkdir "Win64\Debug\dcu"
type nul > "Win64\Debug\build.start"
dcc64 -B -CC -DDEBUG -$D+ -$L+ -VN -NSSystem;Winapi;System.Win;Xml;Data -U"..\common" -E"Win64\Debug" -N0"Win64\Debug\dcu" DLBattery.dpr
set RC=%ERRORLEVEL%
rem the stamp tells tests\battery.bat that this exe belongs to these sources; without it the next call builds again
if "%RC%"=="0" "Win64\Debug\DLBattery.exe" is-current --stamp "Win64\Debug\build.start"
echo BUILD_EXITCODE=%RC%
exit /b %RC%
