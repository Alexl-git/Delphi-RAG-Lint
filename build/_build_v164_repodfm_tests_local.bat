@echo off
REM 1.64 R1 REPO-DFM: build the V164RepoDfmTests console runner (Win64) from THIS checkout.
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0..\tests"
if not exist "dcu-v164repodfm" mkdir "dcu-v164repodfm"
dcc64 -B -Q -NUdcu-v164repodfm -NSSystem;Data;Winapi;System.Win;Data.Win;Xml -U..\src\preprocess;..\src\core;..\src\context;..\src\diagnostics;..\src\doc;..\src\forms;..\src\index;..\src\lint;..\src\lsp;..\src\mcp;..\src\output;..\src\parser;..\src\project;..\src\query;..\src\refactor;..\src\report;..\src\resolver;..\src\sql;..\src\storage;..\src\workspace;..\src\analysis;..\src\lint\v164;..\src\lint\v151;..\third_party\delphi-tree-sitter V164RepoDfmTests.dpr
echo BUILD_EXITCODE=%errorlevel%
