program dl_data_paradox;

{$APPTYPE CONSOLE}

{ drag-lint 1.67 lane PIPEMOD-PDX (SPEC-PIPEMOD section 8.2): dl-data-paradox.exe, the READ-ONLY Paradox data module.
  Win32 ONLY (BDE has no 64-bit build; the .dproj has no Win64 platform, so it cannot be built wrong). Needs an
  installed BDE on the machine and refuses with E_DRIVER_MISSING without one. No arguments = protocol dl-data 1 on
  stdio; arguments = the standalone CLI (--version / --help / --caps, list, describe, export -- the Paradox-to-CSV
  tool). }

uses
  DRagLint.Core.DirWalk in '..\..\..\core\DRagLint.Core.DirWalk.pas',
  DRagLint.PipeMod.Protocol in '..\..\..\pipemod\DRagLint.PipeMod.Protocol.pas',
  DRagLint.PipeMod.Wire in '..\..\..\pipemod\DRagLint.PipeMod.Wire.pas',
  DRagLint.PipeMod.Driver in '..\..\..\pipemod\DRagLint.PipeMod.Driver.pas',
  DRagLint.PipeMod.CsvText in '..\..\..\pipemod\DRagLint.PipeMod.CsvText.pas',
  DRagLint.PipeMod.ModuleMain in '..\..\..\pipemod\DRagLint.PipeMod.ModuleMain.pas',
  PipeMod.Paradox.ShortDir in 'PipeMod.Paradox.ShortDir.pas',
  PipeMod.Paradox.Guard in 'PipeMod.Paradox.Guard.pas',
  PipeMod.Paradox.Driver in 'PipeMod.Paradox.Driver.pas',
  PipeMod.Paradox.Main in 'PipeMod.Paradox.Main.pas',
  DRagLint.Core.Model in '..\..\..\core\DRagLint.Core.Model.pas',
  DRagLint.Core.PageHint in '..\..\..\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\..\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\..\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FormText in '..\..\..\core\DRagLint.Core.FormText.pas',
  DRagLint.Core.ThreadEnd in '..\..\..\core\DRagLint.Core.ThreadEnd.pas';

begin
  ExitCode := RunParadoxModule;
end.