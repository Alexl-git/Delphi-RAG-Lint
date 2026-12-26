@echo off
REM 1.64 R0 REPO-FACTS: build the V164RepoFactsTests console runner (Win64) from THIS checkout.
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0..\tests"
if not exist "dcu-v164repofacts" mkdir "dcu-v164repofacts"
REM PS24-05 (owner): EurekaLog compiled in when it is installed, so a crash leaves a call-stack report (.el). The options are
REM V164RepoFactsTests.eof; ecc32 --el_alter_exe injects them after the compile (an exe without them cannot start) and reads the detailed .map (-GD).
set "ELDIR=C:\Program Files (x86)\Neos Eureka S.r.l\EurekaLog 7"
set ELON=
if exist "%ELDIR%\Bin64\ecc32.exe" set ELON=1
if defined ELON (set "ELOPT=-GD -DEurekaLog;EUREKALOG_VER7 ") else (set ELOPT=)
dcc64 -B -Q %ELOPT%-NUdcu-v164repofacts -NSSystem;Data;Winapi;System.Win;Data.Win;Xml "-U%ELDIR%\Lib\Win64\Release\Studio37;..\src\preprocess;..\src\core;..\src\context;..\src\diagnostics;..\src\doc;..\src\forms;..\src\index;..\src\lint;..\src\lint\v151;..\src\lint\v220;..\src\lint\v280;..\src\ai;..\src\charts;..\src\cli;..\src\config;..\src\pipemod;..\src\site;..\src\lint\fixers;..\src\lint\v152;..\src\lint\v154;..\src\lint\v156;..\src\lint\v163;..\src\lint\v165;..\src\lint\v166;..\src\lint\v167;..\src\lint\v168;..\src\lint\v169;..\src\lint\v171;..\src\lint\v200;..\src\lint\v210;..\src\lsp;..\src\mcp;..\src\output;..\src\parser;..\src\project;..\src\query;..\src\refactor;..\src\report;..\src\resolver;..\src\sql;..\src\storage;..\src\workspace;..\src\analysis;..\src\lint\v164;..\third_party\delphi-tree-sitter" V164RepoFactsTests.dpr
if errorlevel 1 goto :done
if defined ELON "%ELDIR%\Bin64\ecc32.exe" "--el_alter_exe=%CD%\V164RepoFactsTests.dpr;%CD%\V164RepoFactsTests.exe" --el_buildconfig=Debug --el_platform=Win64
if errorlevel 1 (echo ERROR: EurekaLog post-process failed, V164RepoFactsTests.exe deleted & del /Q "V164RepoFactsTests.exe" 2>NUL & echo BUILD_EXITCODE=1 & exit /b 1)
:done
echo BUILD_EXITCODE=%errorlevel%
