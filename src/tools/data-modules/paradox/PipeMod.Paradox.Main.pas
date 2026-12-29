unit PipeMod.Paradox.Main;

{ What dl-data-paradox.exe adds to the module skeleton (DRagLint.PipeMod.ModuleMain, shared with the engine): the switch
  --other-bde, its help lines, and the removal of a CSV file whose table was not read to its end. }

interface

/// <summary>Runs the Paradox module with the command line of the process.</summary>
/// <returns>The exit code: 0 done, 1 done with warnings, 2 refused or failed.</returns>
/// <remarks>After "export" the CSV file of every table that was not read to its end is deleted, so that a file in the
/// folder is always a whole table.</remarks>
function RunParadoxModule: Integer;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  DRagLint.PipeMod.Protocol,
  DRagLint.PipeMod.ModuleMain,
  PipeMod.Paradox.Driver;

const
  ARG_OTHER_BDE = '--other-bde';
  ARG_OUT = '--out';
  VERB_EXPORT = 'export';
  VERB_HELP = '--help';
  PROTOCOL_WAIT_MS = 45_000; // the host gives "open" 60 s
  CLI_WAIT_MS = 3_600_000;
  HELP: array[0..8] of string = (
    'other BDE programs: the BDE shares its memory between all programs of a Windows session. While one of them',
    '            writes a large BLOB, another one can read wrong rows or lose rows without an error. This module',
    '            therefore refuses (E_OTHER_BDE) while another BDE program runs, and stops when one starts during',
    '            the read; runs of this module wait for each other. BDE programs of other Windows sessions are not',
    '            looked for.',
    '            --other-bde allow, or "other-bde":"allow" in the connection: read all the same, with a warning;',
    '            only the number of rows is checked then, and exit code 1 means exported, with a warning.',
    '            A program that opens and closes the BDE within about 2 ms can stay unseen.',
    '            E_SHORT_READ: the number of rows read is not the record count of the table.');

function ArgAfter(const pName: string): string;
begin
  for var i := 1 to ParamCount - 1 do
    if SameText(ParamStr(i), pName) then
      Exit(ParamStr(i + 1));
  Result := '';
end;

{ The file name ModuleMain gives a table. }
function CsvName(const pTable: string): string;
begin
  Result := pTable;
  for var i := 1 to Length(Result) do
    if CharInSet(Result[i], ['\', '/', ':', '*', '?', '"', '<', '>', '|']) or (Result[i] < ' ') then
      Result[i] := '_';
  Result := Result + '.csv';
end;

procedure RemovePartialFiles(const pTables: TStrings);
begin
  for var VTable in pTables do
  begin
    var VFile: string := TPath.Combine(TPath.GetFullPath(ArgAfter(ARG_OUT)), CsvName(VTable));
    if not TFile.Exists(VFile) then
      Continue;
    try
      TFile.Delete(VFile);
      Writeln(ErrOutput, Format('removed %s: the table was not read to its end', [PmAscii(TPath.GetFileName(VFile))]));
    except
      on E: Exception do
        Writeln(ErrOutput, Format('%s holds only a part of the table and could not be removed: %s', [PmAscii(VFile),
          PmAscii(E.Message)]));
    end;
  end;
end;

function RunParadoxModule: Integer;
var
  VOptions: TPdxOptions;
  VPartial: TStringList;
begin
  VPartial := TStringList.Create;
  try
    VOptions := TPdxOptions.Standard;
    VOptions.OtherBde := ArgAfter(ARG_OTHER_BDE);
    VOptions.WaitMs := if ParamCount = 0 then PROTOCOL_WAIT_MS else CLI_WAIT_MS;
    VOptions.OnPartial :=
      procedure(pTable: string)
      begin
        VPartial.Add(pTable);
      end;
    Result := RunModule(ParadoxDriverFactory(VOptions));
    if SameText(ParamStr(1), VERB_EXPORT) then
      RemovePartialFiles(VPartial)
    else if SameText(ParamStr(1), VERB_HELP) then
      for var VLine in HELP do
        Writeln(VLine);
  finally
    VPartial.Free;
  end;
end;

end.
