@echo off
REM Build the RG-PROC procedural-regeneration test runner (Win64) from THIS checkout.
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0..\tests\fieldrepo\regen\proc"
if not exist "dcu" mkdir "dcu"
dcc64 -B -NUdcu -E. -U"..\..\..\..\src\sql;..\..\..\..\src\core;..\..\..\..\src\lint;..\..\..\..\src\lint\v280" -NSSystem;Winapi;System.Win;Data;FireDAC RegenProcTests.dpr
echo BUILD_EXITCODE=%errorlevel%
