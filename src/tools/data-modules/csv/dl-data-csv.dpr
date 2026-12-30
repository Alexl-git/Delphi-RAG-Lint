program dl_data_csv;

{$APPTYPE CONSOLE}

{ drag-lint 1.67 lane PIPEMOD-CSV (SPEC-PIPEMOD section 8.3): dl-data-csv.exe, the CSV data module (Win64). It reads a
  folder of UTF-8 CSV files in the regeneration seed dialect (export.json beside them restores the column types) and
  writes a NEW, job-owned folder (write-new: one batch = append + FlushFileBuffers + the committed length recorded in
  .dl-data-job). No arguments = protocol dl-data 1 on stdio; arguments = the standalone CLI (list / describe /
  export / import --new). }

uses
  DRagLint.Core.DirWalk in '..\..\..\core\DRagLint.Core.DirWalk.pas',
  DRagLint.PipeMod.Protocol in '..\..\..\pipemod\DRagLint.PipeMod.Protocol.pas',
  DRagLint.PipeMod.Wire in '..\..\..\pipemod\DRagLint.PipeMod.Wire.pas',
  DRagLint.PipeMod.Driver in '..\..\..\pipemod\DRagLint.PipeMod.Driver.pas',
  DRagLint.PipeMod.CsvText in '..\..\..\pipemod\DRagLint.PipeMod.CsvText.pas',
  DRagLint.PipeMod.ModuleMain in '..\..\..\pipemod\DRagLint.PipeMod.ModuleMain.pas',
  PipeMod.Csv.Driver in 'PipeMod.Csv.Driver.pas',
  DRagLint.Core.Model in '..\..\..\core\DRagLint.Core.Model.pas',
  DRagLint.Core.PageHint in '..\..\..\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\..\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\..\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FormText in '..\..\..\core\DRagLint.Core.FormText.pas',
  DRagLint.Core.ThreadEnd in '..\..\..\core\DRagLint.Core.ThreadEnd.pas';

begin
  ExitCode := RunModule(CsvDriverFactory());
end.