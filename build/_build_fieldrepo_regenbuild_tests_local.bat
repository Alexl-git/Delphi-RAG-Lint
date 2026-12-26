@echo off
REM Build the regen-build test runner (Win64, 1.65 lane RG-B) from THIS checkout.
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0..\tests\fieldrepo\regen\build"
if not exist "dcu" mkdir "dcu"
dcc64 -B -NUdcu -E. -U"..\..\..\..\src\sql;..\..\..\..\src\cli;..\..\..\..\src\core;..\..\..\..\src\lint;..\..\..\..\src\lint\v280;..\..\..\..\src\pipemod;..\..\..\..\src\tools\data-modules\firebird" -NSSystem;Winapi;System.Win;Data;FireDAC RegenBuildTests.dpr
echo BUILD_EXITCODE=%errorlevel%