@echo off
REM Build dl-data-csv.exe (1.67 lane PIPEMOD-CSV). Win64 only (SPEC-PIPEMOD section 9). Output: .\Win64\Debug\.
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0"
msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal dl-data-csv.dproj
echo BUILD_EXITCODE=%errorlevel%