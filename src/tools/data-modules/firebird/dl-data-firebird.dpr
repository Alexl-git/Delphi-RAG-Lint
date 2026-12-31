program dl_data_firebird;

{$APPTYPE CONSOLE}

{ drag-lint 1.67 lane PIPEMOD-FB (SPEC-PIPEMOD section 8.1): dl-data-firebird.exe (Win64), the Firebird read / write-new
  data module. No arguments = protocol dl-data 1 on stdio; arguments = the standalone CLI (list / describe / export).
  The row code is copied from DRagLint.FieldRepo.RegenBuildFb (see PipeMod.Firebird.Driver). }

uses
  DRagLint.Core.DirWalk in '..\..\..\core\DRagLint.Core.DirWalk.pas',
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Stan.Pool,
  FireDAC.Phys.FB,
  FireDAC.Phys.FBDef,
  FireDAC.ConsoleUI.Wait,
  FireDAC.DApt,
  DRagLint.PipeMod.Protocol in '..\..\..\pipemod\DRagLint.PipeMod.Protocol.pas',
  DRagLint.PipeMod.Wire in '..\..\..\pipemod\DRagLint.PipeMod.Wire.pas',
  DRagLint.PipeMod.Driver in '..\..\..\pipemod\DRagLint.PipeMod.Driver.pas',
  DRagLint.PipeMod.CsvText in '..\..\..\pipemod\DRagLint.PipeMod.CsvText.pas',
  DRagLint.PipeMod.ModuleMain in '..\..\..\pipemod\DRagLint.PipeMod.ModuleMain.pas',
  DRagLint.Sql.FbConnString in '..\..\..\sql\DRagLint.Sql.FbConnString.pas',
  PipeMod.Firebird.Driver in 'PipeMod.Firebird.Driver.pas',
  DRagLint.Core.Model in '..\..\..\core\DRagLint.Core.Model.pas',
  DRagLint.Core.PageHint in '..\..\..\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\..\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\..\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FormText in '..\..\..\core\DRagLint.Core.FormText.pas',
  DRagLint.Core.ThreadEnd in '..\..\..\core\DRagLint.Core.ThreadEnd.pas';

begin
  ExitCode := RunModule(FirebirdDriverFactory());
end.
