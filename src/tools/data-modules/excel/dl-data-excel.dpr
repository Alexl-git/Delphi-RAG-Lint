program dl_data_excel;

{$APPTYPE CONSOLE}

{ drag-lint 2.2 lane D03 (SPEC-PIPEMOD section 8.4): dl-data-excel.exe, the READ-ONLY Excel data module (Win64). It
  reads the sheets of an .xlsx workbook through the Excel reader core (System.Zip + an XML pull pass; no Excel, no OLE,
  no ACE driver) and delivers each sheet as a table. No arguments = protocol dl-data 1 on stdio; arguments = the
  standalone CLI (--version / --help / --caps, list, describe, export -- the Excel-to-CSV tool). }

uses
  DRagLint.PipeMod.Protocol in '..\..\..\pipemod\DRagLint.PipeMod.Protocol.pas',
  DRagLint.PipeMod.Wire in '..\..\..\pipemod\DRagLint.PipeMod.Wire.pas',
  DRagLint.PipeMod.Driver in '..\..\..\pipemod\DRagLint.PipeMod.Driver.pas',
  DRagLint.PipeMod.CsvText in '..\..\..\pipemod\DRagLint.PipeMod.CsvText.pas',
  DRagLint.PipeMod.ModuleMain in '..\..\..\pipemod\DRagLint.PipeMod.ModuleMain.pas',
  DRagLint.PipeMod.XlsxReader.Xml in 'DRagLint.PipeMod.XlsxReader.Xml.pas',
  DRagLint.PipeMod.XlsxReader.Infer in 'DRagLint.PipeMod.XlsxReader.Infer.pas',
  DRagLint.PipeMod.XlsxReader in 'DRagLint.PipeMod.XlsxReader.pas',
  PipeMod.Excel.Driver in 'PipeMod.Excel.Driver.pas';

begin
  ExitCode := RunModule(ExcelDriverFactory());
end.
