@echo off
REM Build the repo write-grid banded / layout fixture loader (1.61 FR2-VIEWS-W) in the folder given (a copy of the fixture).
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~1"
if not exist dcu mkdir dcu
dcc64 -B -Q -NUdcu -E. "-Uc:\Program Files (x86)\DevExpress\VCL\Library\RS37\Win64" -NSSystem;Winapi;System.Win;Data;FireDAC;Vcl GridViewsLoad.dpr
echo BUILD_EXITCODE=%errorlevel%
