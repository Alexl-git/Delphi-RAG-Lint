@echo off
REM Build the Write to Grid diff dialog tests (drag-lint 1.62 lane GRIDPROP, Win64) from THIS checkout.
REM Usage: _build_plugin_gridprop_tests_local.bat [outdir]   (the tree-sitter DLLs are staged beside the exe)
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0..\tests\plugin\gridprop"
set OUT=%~1
if "%OUT%"=="" set OUT=.
if not exist "%OUT%\dcu" mkdir "%OUT%\dcu"
set S=..\..\..\src
dcc64 -B -NU"%OUT%\dcu" -E"%OUT%" -U"%S%\sql;%S%\lsp;%S%\parser;%S%\doc;%S%\query;%S%\refactor;%S%\core;%S%\diagnostics;%S%\index;%S%\storage;%S%\lint;%S%\analysis;%S%\preprocess;%S%\delphi-plugin;..\..\..\third_party\delphi-tree-sitter" -NSSystem;Winapi;System.Win;Data;FireDAC;Vcl GridPropDiffModelTests.dpr
set RC=%errorlevel%
copy /Y "..\..\..\third_party\dll-win64\tree-sitter*.dll" "%OUT%" >NUL
echo BUILD_EXITCODE=%RC%