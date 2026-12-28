@echo off
call "%~dp0build\rsvars64.bat"
msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:normal "C:\Projects\Delphi-RAG-lint\src\delphi-plugin\dclDragLintWizard.dproj"
