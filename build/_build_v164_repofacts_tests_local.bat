@echo off
REM 1.64 R0 REPO-FACTS: build the V164RepoFactsTests console runner (Win64) from THIS checkout.
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0..\tests"
if not exist "dcu-v164repofacts" mkdir "dcu-v164repofacts"
dcc64 -B -Q -NUdcu-v164repofacts -NSSystem;Data;Winapi;System.Win;Data.Win;Xml -U..\src\preprocess;..\src\core;..\src\context;..\src\diagnostics;..\src\doc;..\src\forms;..\src\index;..\src\lint;..\src\lsp;..\src\mcp;..\src\output;..\src\parser;..\src\project;..\src\query;..\src\refactor;..\src\report;..\src\resolver;..\src\sql;..\src\storage;..\src\workspace;..\src\analysis;..\src\lint\v164;..\third_party\delphi-tree-sitter V164RepoFactsTests.dpr
echo BUILD_EXITCODE=%errorlevel%