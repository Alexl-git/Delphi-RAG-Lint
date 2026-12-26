@echo off
REM Build the field-repository lookup source resolver tests (Win64, 1.62 lane LOOKUP-RES) from THIS checkout.
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0..\tests\fieldrepo"
if not exist "dcu" mkdir "dcu"
set S=..\..\src
dcc64 -B -NUdcu -E. -U"%S%\sql;%S%\project;%S%\lsp;%S%\parser;%S%\doc;%S%\query;%S%\refactor;%S%\core;%S%\diagnostics;%S%\index;%S%\storage;%S%\lint;%S%\lint\v151;%S%\lint\v220;%S%\lint\v280;%S%\ai;%S%\charts;%S%\cli;%S%\config;%S%\context;%S%\forms;%S%\mcp;%S%\output;%S%\pipemod;%S%\report;%S%\resolver;%S%\site;%S%\workspace;%S%\lint\fixers;%S%\lint\v152;%S%\lint\v154;%S%\lint\v156;%S%\lint\v163;%S%\lint\v164;%S%\lint\v165;%S%\lint\v166;%S%\lint\v167;%S%\lint\v168;%S%\lint\v169;%S%\lint\v171;%S%\lint\v200;%S%\lint\v210;%S%\analysis;%S%\preprocess;..\..\third_party\delphi-tree-sitter" -NSSystem;Winapi;System.Win;Data;FireDAC;Vcl LookupSourceTests.dpr
set RC=%errorlevel%
copy /Y "..\..\third_party\dll-win64\tree-sitter*.dll" . >NUL
echo BUILD_EXITCODE=%RC%
