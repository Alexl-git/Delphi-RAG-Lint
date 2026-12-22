@echo off
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cd /D "%~dp0"
if not exist ..\dcu_t mkdir ..\dcu_t
dcc32 -U"..\..\..\analysis;..\..\..\charts;..\..\..\cli;..\..\..\config;..\..\..\context;..\..\..\core;..\..\..\delphi-plugin;..\..\..\diagnostics;..\..\..\doc;..\..\..\forms;..\..\..\index;..\..\..\lint;..\..\..\lint\v151;..\..\..\lint\v220;..\..\..\ai;..\..\..\pipemod;..\..\..\site;..\..\..\lint\fixers;..\..\..\lint\v152;..\..\..\lint\v154;..\..\..\lint\v156;..\..\..\lint\v163;..\..\..\lint\v164;..\..\..\lint\v165;..\..\..\lint\v166;..\..\..\lint\v167;..\..\..\lint\v168;..\..\..\lint\v169;..\..\..\lint\v171;..\..\..\lint\v200;..\..\..\lint\v210;..\..\..\lsp;..\..\..\mcp;..\..\..\output;..\..\..\parser;..\..\..\preprocess;..\..\..\project;..\..\..\query;..\..\..\refactor;..\..\..\report;..\..\..\resolver;..\..\..\sql;..\..\..\storage;..\..\..\workspace" -B -NU..\dcu_t -E. -NSSystem;Winapi;System.Win ProjectCtxTests.dpr
echo BUILD_EXITCODE=%errorlevel%
