@echo off
REM Build the Write to Grid diff dialog tests (drag-lint 1.62 lane GRIDPROP, Win64) from THIS checkout.
REM Usage: _build_plugin_gridprop_tests_local.bat [outdir]   (the tree-sitter DLLs are staged beside the exe)
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0..\tests\plugin\gridprop"
set OUT=%~1
if "%OUT%"=="" set OUT=.
if not exist "%OUT%\dcu" mkdir "%OUT%\dcu"
set S=..\..\..\src
dcc64 -B -NU"%OUT%\dcu" -E"%OUT%" -U"%S%\sql;%S%\lsp;%S%\parser;%S%\doc;%S%\query;%S%\refactor;%S%\core;%S%\diagnostics;%S%\index;%S%\storage;%S%\lint;%S%\lint\v151;%S%\lint\v220;%S%\lint\v280;%S%\ai;%S%\charts;%S%\cli;%S%\config;%S%\context;%S%\forms;%S%\mcp;%S%\output;%S%\pipemod;%S%\project;%S%\report;%S%\resolver;%S%\site;%S%\workspace;%S%\lint\fixers;%S%\lint\v152;%S%\lint\v154;%S%\lint\v156;%S%\lint\v163;%S%\lint\v164;%S%\lint\v165;%S%\lint\v166;%S%\lint\v167;%S%\lint\v168;%S%\lint\v169;%S%\lint\v171;%S%\lint\v200;%S%\lint\v210;%S%\analysis;%S%\preprocess;%S%\delphi-plugin;..\..\..\third_party\delphi-tree-sitter" -NSSystem;Winapi;System.Win;Data;FireDAC;Vcl GridPropDiffModelTests.dpr
set RC=%errorlevel%
copy /Y "..\..\..\third_party\dll-win64\tree-sitter*.dll" "%OUT%" >NUL
echo BUILD_EXITCODE=%RC%