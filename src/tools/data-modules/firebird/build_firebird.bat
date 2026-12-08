@echo off
REM Build dl-data-firebird.exe (1.67 lane PIPEMOD-FB), Win64 only. Output: .\Win64\Debug\.
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0"
msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal dl-data-firebird.dproj
echo BUILD_EXITCODE=%errorlevel%
