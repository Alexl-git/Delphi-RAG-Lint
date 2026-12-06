@echo off
REM Build the dl-data-firebird tests (1.67 lane PIPEMOD-FB), Win64, from THIS checkout.
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0"
if not exist "dcu" mkdir "dcu"
dcc64 -B -NUdcu -E. -U"..\..\..\src\pipemod;..\..\..\src\sql;..\..\..\src\cli;..\..\..\src\core;..\..\..\src\lint;..\..\..\src\tools\data-modules\firebird" -NSSystem;Winapi;System.Win;Data;FireDAC PipeModFirebirdTests.dpr
echo BUILD_EXITCODE=%errorlevel%
