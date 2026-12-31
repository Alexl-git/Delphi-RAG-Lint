program dl_data_excel;

{$APPTYPE CONSOLE}

{ drag-lint 2.2 lane D03 (SPEC-PIPEMOD section 8.4): dl-data-excel.exe, the Excel data module (Win64). It reads the
  sheets of an .xlsx workbook through the Excel reader core (System.Zip + an XML pull pass; no Excel, no OLE, no ACE
  driver) and delivers each sheet as a table; since 2.4 (lane XLSXW24) it also writes a NEW workbook (write-new +
  finish) through the writer core. No arguments = protocol dl-data 1 on stdio; arguments = the
  standalone CLI (--version / --help / --caps, list, describe, export -- the Excel-to-CSV tool). }

uses
  DRagLint.Core.DirWalk in '..\..\..\core\DRagLint.Core.DirWalk.pas',
  DRagLint.PipeMod.Protocol in '..\..\..\pipemod\DRagLint.PipeMod.Protocol.pas',
  DRagLint.PipeMod.Wire in '..\..\..\pipemod\DRagLint.PipeMod.Wire.pas',
  DRagLint.PipeMod.Driver in '..\..\..\pipemod\DRagLint.PipeMod.Driver.pas',
  DRagLint.PipeMod.CsvText in '..\..\..\pipemod\DRagLint.PipeMod.CsvText.pas',
  DRagLint.PipeMod.ModuleMain in '..\..\..\pipemod\DRagLint.PipeMod.ModuleMain.pas',
  DRagLint.PipeMod.XlsxNames in '..\..\..\pipemod\DRagLint.PipeMod.XlsxNames.pas',
  DRagLint.PipeMod.XlsxReader.Xml in 'DRagLint.PipeMod.XlsxReader.Xml.pas',
  DRagLint.PipeMod.XlsxReader.Infer in 'DRagLint.PipeMod.XlsxReader.Infer.pas',
  DRagLint.PipeMod.XlsxReader in 'DRagLint.PipeMod.XlsxReader.pas',
  DRagLint.PipeMod.XlsxWriter in 'DRagLint.PipeMod.XlsxWriter.pas',
  DRagLint.PipeMod.XlsxTarget in 'DRagLint.PipeMod.XlsxTarget.pas',
  PipeMod.Excel.Driver in 'PipeMod.Excel.Driver.pas',
  DRagLint.Core.Model in '..\..\..\core\DRagLint.Core.Model.pas',
  DRagLint.Core.PageHint in '..\..\..\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\..\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\..\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FormText in '..\..\..\core\DRagLint.Core.FormText.pas',
  DRagLint.Core.ThreadEnd in '..\..\..\core\DRagLint.Core.ThreadEnd.pas';

begin
  ExitCode := RunModule(ExcelDriverFactory());
end.
