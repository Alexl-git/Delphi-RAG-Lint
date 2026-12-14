@echo off
REM 1.69 LSPV-SPIKE: builds tools\lspv-spike\Win64\LspvSpike.exe (not shipped). Run from anywhere.
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
if errorlevel 1 exit /b 1
cd /D "%~dp0"
if not exist Win64\dcu mkdir Win64\dcu
dcc64 -B -Q -NSSystem;Winapi;System.Win -EWin64 -NUWin64\dcu LspvSpike.dpr
exit /b %ERRORLEVEL%
