unit PipeMod.Paradox.Main;

{ What dl-data-paradox.exe adds to the module skeleton (DRagLint.PipeMod.ModuleMain, shared with the engine): the switch
  --other-bde and its help lines. }

interface

/// <summary>Runs the Paradox module with the command line of the process.</summary>
/// <returns>The exit code: 0 done, 1 done with warnings, 2 refused or failed.</returns>
function RunParadoxModule: Integer;

implementation

uses
  System.SysUtils,
  DRagLint.PipeMod.ModuleMain,
  PipeMod.Paradox.Driver;

const
  ARG_OTHER_BDE = '--other-bde';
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

function RunParadoxModule: Integer;
var
  VOptions: TPdxOptions;
begin
  VOptions := TPdxOptions.Standard;
  VOptions.OtherBde := ArgAfter(ARG_OTHER_BDE);
  VOptions.WaitMs := if ParamCount = 0 then PROTOCOL_WAIT_MS else CLI_WAIT_MS;
  Result := RunModule(ParadoxDriverFactory(VOptions));
  if SameText(ParamStr(1), VERB_HELP) then
    for var VLine in HELP do
      Writeln(VLine);
end;

end.
