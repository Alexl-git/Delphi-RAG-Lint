@echo off
REM Build the dl-data-firebird tests (1.67 lane PIPEMOD-FB), Win64, from THIS checkout. Output: this folder,
REM or the folder given as the first argument (exe there, dcus in its dcu-fbtests\).
set "BIN=."
set "DCU=dcu"
if not "%~1"=="" set "BIN=%~f1"
if not "%~1"=="" set "DCU=%~f1\dcu-fbtests"
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0"
if not exist "%DCU%" mkdir "%DCU%"
dcc64 -B -NU"%DCU%" -E"%BIN%" -U"..\..\..\src\pipemod;..\..\..\src\sql;..\..\..\src\cli;..\..\..\src\core;..\..\..\src\lint;..\..\..\src\lint\v280;..\..\..\src\tools\data-modules\firebird" -NSSystem;Winapi;System.Win;Data;FireDAC PipeModFirebirdTests.dpr
echo BUILD_EXITCODE=%errorlevel%
