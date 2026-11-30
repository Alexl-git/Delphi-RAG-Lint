@echo off
REM Build the field-repository schema-7 (slice 2) test runner (Win64, 1.61 lane FRAME2) from THIS checkout.
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0..\tests\fieldrepo"
if not exist "dcu" mkdir "dcu"
dcc64 -B -NUdcu -E. -U"..\..\src\sql" -NSSystem;Winapi;System.Win;Data;FireDAC Slice2SchemaTests.dpr
echo BUILD_EXITCODE=%errorlevel%