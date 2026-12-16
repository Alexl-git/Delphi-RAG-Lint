@echo off
REM Build dl-console.exe (Win64 Debug) -- the stand-alone DL Console (v170 CONSOLE-S1). Plain VCL, no third-party units.
REM
REM Builds only: the exe stays in src\tools\dl-console\Win64\Debug. It looks for drag-lint.exe beside itself, then in the
REM sibling folder dll-win64; from a build tree start it with --engine <drag-lint.exe>.
setlocal
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
if errorlevel 1 exit /b 1

cd /D "%~dp0..\src\tools\dl-console"
msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal dl-console.dproj
if errorlevel 1 exit /b 1
echo OK: built Win64 dl-console.exe
endlocal
