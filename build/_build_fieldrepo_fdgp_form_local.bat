@echo off
REM Build the repo write-grid FDGridProvider fixture form loader (1.63 lane FR3-WRITE) in the folder given (a copy of
REM the fixture). FDGridProvider and ORM3 COMMON\Flat are compiled from source, READ ONLY: every dcu goes to .\dcu.
REM FDGP_ROOT / ORM3_FLAT override the default locations.
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~1"
if not exist dcu mkdir dcu
if "%FDGP_ROOT%"=="" set FDGP_ROOT=C:\Projects\FDGridProvider
if "%ORM3_FLAT%"=="" set ORM3_FLAT=C:\Projects\DB\ORM3\COMMON\Flat
dcc64 -B -Q -NUdcu -E. "-U%FDGP_ROOT%\Source;%ORM3_FLAT%;c:\Program Files (x86)\DevExpress\VCL\Library\RS37\Win64" -NSSystem;Winapi;System.Win;Data;FireDAC;Vcl GridFdgpLoad.dpr
echo BUILD_EXITCODE=%errorlevel%
