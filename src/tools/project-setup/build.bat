@echo off
call "%~dp0..\..\..\build\rsvars64.bat"
cd /D "%~dp0"
if not exist dcu mkdir dcu
REM dl-project-setup.res is checked in (manifest asInvoker; regenerate with rc.exe from the .rc)
REM -$O-: with optimiser the 32-bit compiler translates 'X:= X or A and B' in a for-in loop wrongly (2.13; DLTester v1691win32sql)
dcc32 -$O- -U"..\..\analysis;..\..\charts;..\..\cli;..\..\config;..\..\context;..\..\core;..\..\delphi-plugin;..\..\diagnostics;..\..\doc;..\..\forms;..\..\index;..\..\lint;..\..\lint\v151;..\..\lint\v220;..\..\ai;..\..\pipemod;..\..\site;..\..\lint\fixers;..\..\lint\v152;..\..\lint\v154;..\..\lint\v156;..\..\lint\v163;..\..\lint\v164;..\..\lint\v165;..\..\lint\v166;..\..\lint\v167;..\..\lint\v168;..\..\lint\v169;..\..\lint\v171;..\..\lint\v200;..\..\lint\v210;..\..\lsp;..\..\mcp;..\..\output;..\..\parser;..\..\preprocess;..\..\project;..\..\query;..\..\refactor;..\..\report;..\..\resolver;..\..\sql;..\..\storage;..\..\workspace" -B -NUdcu -E. -NSSystem;Winapi;System.Win;Vcl;Vcl.Imaging dl-project-setup.dpr
echo BUILD_EXITCODE=%errorlevel%
