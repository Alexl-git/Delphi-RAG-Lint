@echo off
REM Build the field-repository schema-8 facts capture test runner (Win64, 1.63 lane RG-MODEL.2) from THIS checkout.
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0..\tests\fieldrepo"
if not exist "dcu" mkdir "dcu"
dcc64 -B -NUdcu -E. -U"..\..\src\sql" -NSSystem;Winapi;System.Win;Data;FireDAC Facts8Tests.dpr
echo BUILD_EXITCODE=%errorlevel%
