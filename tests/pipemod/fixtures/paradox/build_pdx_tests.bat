@echo off
REM Build PdxTests.exe (1.67 lane PIPEMOD-PDX) from THIS checkout. Win32 only (BDE). Output: .\bin\Win32\.
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0"
if not exist "dcu\Win32" mkdir "dcu\Win32"
if not exist "bin\Win32" mkdir "bin\Win32"
dcc32 -B -NU"dcu\Win32" -E"bin\Win32" -U"..\..\..\..\src\pipemod;..\..\..\..\src\core;..\..\..\..\src\tools\data-modules\paradox" -NSSystem;Winapi;System.Win;Data;Bde PdxTests.dpr
echo BUILD_EXITCODE=%errorlevel%