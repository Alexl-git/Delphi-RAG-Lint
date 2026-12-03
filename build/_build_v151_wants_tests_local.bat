@echo off
REM FIX165 item 4: build the V151WantsTests console runner (Win64) from THIS checkout. Extra dcc args (e.g. -DBASE_API -U<dir first>) via %*.
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0..\tests"
if not exist "dcu-v151wants" mkdir "dcu-v151wants"
dcc64 -B -Q %* -NUdcu-v151wants -NSSystem;Data;Winapi;System.Win;Data.Win;Xml -U..\src\preprocess;..\src\core;..\src\context;..\src\diagnostics;..\src\doc;..\src\forms;..\src\index;..\src\lint;..\src\lsp;..\src\mcp;..\src\output;..\src\parser;..\src\project;..\src\query;..\src\refactor;..\src\report;..\src\resolver;..\src\sql;..\src\storage;..\src\workspace;..\src\analysis;..\src\lint\v164;..\src\lint\v151;..\third_party\delphi-tree-sitter V151WantsTests.dpr
echo BUILD_EXITCODE=%errorlevel%