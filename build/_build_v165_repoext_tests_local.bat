@echo off
REM 1.65 R3a REPO-EXT: build the V165RepoExtTests console runner (Win64) from THIS checkout.
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0..\tests"
if not exist "dcu-v165repoext" mkdir "dcu-v165repoext"
dcc64 -B -Q -NUdcu-v165repoext -NSSystem;Data;Winapi;System.Win;Data.Win;Xml -U..\src\preprocess;..\src\core;..\src\context;..\src\diagnostics;..\src\doc;..\src\forms;..\src\index;..\src\lint;..\src\lsp;..\src\mcp;..\src\output;..\src\parser;..\src\project;..\src\query;..\src\refactor;..\src\report;..\src\resolver;..\src\sql;..\src\storage;..\src\workspace;..\src\analysis;..\src\lint\v164;..\src\lint\v165;..\src\lint\v151;..\third_party\delphi-tree-sitter V165RepoExtTests.dpr
echo BUILD_EXITCODE=%errorlevel%
