@echo off
REM Build the regen-verify test runner (Win64, 1.64 lane RG-A) from THIS checkout.
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0..\tests\fieldrepo\regen\verify"
if not exist "dcu" mkdir "dcu"
dcc64 -B -NUdcu -E. -U"..\..\..\..\src\sql;..\..\..\..\src\cli;..\..\..\..\src\core;..\..\..\..\src\lint;..\..\..\..\src\lint\v280;..\..\..\..\src\pipemod" -NSSystem;Winapi;System.Win;Data;FireDAC RegenVerifyTests.dpr
echo BUILD_EXITCODE=%errorlevel%
