program dl_data_fake;

{$APPTYPE CONSOLE}

{ drag-lint 1.67 lane PIPEMOD-CORE (SPEC-PIPEMOD section 7 item 2): dl-data-fake.exe, the deterministic read / write test
  module of the conformance suite (Win64 AND Win32). No arguments = protocol dl-data 1 on stdio; arguments = the
  standalone CLI. Fault switches: see PipeMod.FakeDriver. Test-only: never staged into modules\ of a release. }

uses
  DRagLint.Core.DirWalk in '..\..\..\core\DRagLint.Core.DirWalk.pas',
  DRagLint.PipeMod.Protocol in '..\..\..\pipemod\DRagLint.PipeMod.Protocol.pas',
  DRagLint.PipeMod.Wire in '..\..\..\pipemod\DRagLint.PipeMod.Wire.pas',
  DRagLint.PipeMod.Driver in '..\..\..\pipemod\DRagLint.PipeMod.Driver.pas',
  DRagLint.PipeMod.CsvText in '..\..\..\pipemod\DRagLint.PipeMod.CsvText.pas',
  DRagLint.PipeMod.ModuleMain in '..\..\..\pipemod\DRagLint.PipeMod.ModuleMain.pas',
  PipeMod.FakeDriver in '..\..\..\..\tests\pipemod\PipeMod.FakeDriver.pas',
  DRagLint.Core.Model in '..\..\..\core\DRagLint.Core.Model.pas',
  DRagLint.Core.PageHint in '..\..\..\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\..\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\..\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FormText in '..\..\..\core\DRagLint.Core.FormText.pas',
  DRagLint.Core.ThreadEnd in '..\..\..\core\DRagLint.Core.ThreadEnd.pas';

begin
  ExitCode := RunModule(FakeDriverFactory(''));
end.