@echo off
REM Build the field-repository ORM / DataService generator tests (lane TTGEN) (Win64) from THIS checkout.
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
REM src\core: DRagLint.FieldRepo.OrmGen reads its input through DRagLint.Core.Encoding (GHTRIAGE #16, 1.52).
cd /D "%~dp0..\tests\fieldrepo"
if not exist "dcu" mkdir "dcu"
REM The event names reach the form reader, which loads the parser: its two DLLs lie beside the exe.
copy /Y "..\..\third_party\dll-win64\tree-sitter*.dll" . >NUL
dcc64 -B -NUdcu -E. -U"..\..\src\sql;..\..\src\lsp;..\..\src\parser;..\..\src\doc;..\..\src\query;..\..\src\refactor;..\..\src\core;..\..\src\diagnostics;..\..\src\index;..\..\src\storage;..\..\src\lint;..\..\src\lint\v151;..\..\src\lint\v220;..\..\src\lint\v280;..\..\src\ai;..\..\src\charts;..\..\src\cli;..\..\src\config;..\..\src\context;..\..\src\forms;..\..\src\mcp;..\..\src\output;..\..\src\pipemod;..\..\src\project;..\..\src\report;..\..\src\resolver;..\..\src\site;..\..\src\workspace;..\..\src\lint\fixers;..\..\src\lint\v152;..\..\src\lint\v154;..\..\src\lint\v156;..\..\src\lint\v163;..\..\src\lint\v164;..\..\src\lint\v165;..\..\src\lint\v166;..\..\src\lint\v167;..\..\src\lint\v168;..\..\src\lint\v169;..\..\src\lint\v171;..\..\src\lint\v200;..\..\src\lint\v210;..\..\src\analysis;..\..\src\preprocess;..\..\third_party\delphi-tree-sitter" -NSSystem;Winapi;System.Win;Data;FireDAC OrmGenTests.dpr
echo BUILD_EXITCODE=%errorlevel%