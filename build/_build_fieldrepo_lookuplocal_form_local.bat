@echo off
REM Compile the applied lookup fixture in %1 (App.dpr + its forms; Win64, 1.62 lane LOOKUP-LOCAL).
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~1"
if not exist dcu mkdir dcu
dcc64 -B -Q -NUdcu -E. -NSSystem;Winapi;System.Win;Data;FireDAC;Vcl App.dpr
echo BUILD_EXITCODE=%errorlevel%
