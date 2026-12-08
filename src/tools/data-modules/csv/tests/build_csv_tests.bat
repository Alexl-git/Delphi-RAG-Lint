@echo off
REM Build the dl-data-csv driver tests (1.67 lane PIPEMOD-CSV) from THIS checkout (Win64). Output: .\bin\Win64\.
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0"
if not exist "dcu\Win64" mkdir "dcu\Win64"
if not exist "bin\Win64" mkdir "bin\Win64"
dcc64 -B -NU"dcu\Win64" -E"bin\Win64" -U"..;..\..\..\..\pipemod;..\..\..\..\core" -NSSystem;Winapi;System.Win;Data CsvDriverTests.dpr
echo BUILD_EXITCODE=%errorlevel%