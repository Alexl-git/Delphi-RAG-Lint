@echo off
REM Build dl-data-excel.exe (2.2 lane D03). Win64 only (SPEC-PIPEMOD section 9). Output: .\Win64\Debug\.
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0"
msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal dl-data-excel.dproj
echo BUILD_EXITCODE=%errorlevel%