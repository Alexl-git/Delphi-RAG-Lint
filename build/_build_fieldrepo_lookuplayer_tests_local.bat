@echo off
REM Build the tier 3 lookup layer test runner (Win64, 1.62 lane LOOKUP-LAYER) from THIS checkout.
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0..\tests\fieldrepo"
if not exist "dcu" mkdir "dcu"
dcc64 -B -NUdcu -E. -U"..\..\src\sql;..\..\src\project;..\..\src\core;..\..\src\lint;..\..\src\lint\v151;..\..\src\lint\v220;..\..\src\lint\v280;..\..\src\ai;..\..\src\charts;..\..\src\cli;..\..\src\context;..\..\src\forms;..\..\src\mcp;..\..\src\output;..\..\src\pipemod;..\..\src\report;..\..\src\resolver;..\..\src\site;..\..\src\workspace;..\..\src\lint\fixers;..\..\src\lint\v152;..\..\src\lint\v154;..\..\src\lint\v156;..\..\src\lint\v163;..\..\src\lint\v164;..\..\src\lint\v165;..\..\src\lint\v166;..\..\src\lint\v167;..\..\src\lint\v168;..\..\src\lint\v169;..\..\src\lint\v171;..\..\src\lint\v200;..\..\src\lint\v210;..\..\src\preprocess;..\..\src\parser;..\..\src\doc;..\..\src\query;..\..\src\refactor;..\..\src\storage;..\..\src\analysis;..\..\src\config;..\..\src\index;..\..\src\lsp;..\..\src\diagnostics;..\..\third_party\delphi-tree-sitter" -NSSystem;Winapi;System.Win;Data;FireDAC LookupLayerTests.dpr
echo BUILD_EXITCODE=%errorlevel%