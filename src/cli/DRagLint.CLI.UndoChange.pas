unit DRagLint.CLI.UndoChange;

{ drag-lint 2.12, lane FMT312: the `undo-change` verb. Takes back the last change that format-method --apply or lint --fix --apply wrote to a
  file. DRagLint.Refactor.LastChange does the work. The accepted flags are in ONE table named UNDO_CHANGE_FLAG_NAMES, which the docs-sync
  guard (check 9) reads. }

interface

type
  /// <summary>The flags `undo-change` accepts.</summary>
  TUndoChangeFlag = (ufIn, ufJson, ufHelp, ufOutputEncoding);

const
  /// <summary>The spelling of each flag; the docs-sync guard reads this table as the verb's accepted-flag set.</summary>
  UNDO_CHANGE_FLAG_NAMES: array[TUndoChangeFlag] of string = ('--in', '--json', '--help', '--output-encoding');

/// <summary>Runs the `undo-change` verb from the process command line (ParamStr(2) onwards).</summary>
/// <returns>0 = taken back; 1 = there is nothing to take back, or a file was changed since: nothing was written; 2 = usage error;
/// 3 = unknown flag.</returns>
function RunUndoChangeVerb: Integer;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  DRagLint.Core.CliError, // dl:unit DRagLint.Core.CliError accepted -- the unknown-flag text every verb uses
  DRagLint.Core.JsonFile,
  DRagLint.CLI.HelpText,
  DRagLint.Refactor.LastChange;

const
  VERB_NAME = 'undo-change';
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  EXIT_UNKNOWN_FLAG = 3;
  FIRST_ARG = 2; { ParamStr(1) is the verb }
  JSON_INDENT = 2;
  SCHEMA = 'undo-change/1';

function AnswerJson(const pFile, pResult, pBackup, pMessage: string; const pFiles: TArray<string>): string;
begin
  var Root:= TJSONObject.Create;
  try
    Root.AddPair('schema', SCHEMA).AddPair('file', pFile).AddPair('result', pResult).AddPair('backup', pBackup).AddPair('message', pMessage);
    var Files:= TJSONArray.Create;
    Root.AddPair('files', Files);
    for var FileName in pFiles do
      Files.Add(FileName);
    Result:= JsonDocText(Root, JSON_INDENT) + sLineBreak;
  finally
    Root.Free;
  end;
end;

function Fail(const pWhy: string; pCode: Integer): Integer;
begin
  Writeln(ErrOutput, 'ERROR: ', VERB_NAME, ': ', pWhy);
  if pCode = EXIT_USAGE then
    Writeln(ErrOutput, '       usage: drag-lint undo-change --in <file> [--json]');
  Flush(ErrOutput);
  Result:= pCode;
end;

function TakeBack(const pFile: string; pAsJson: Boolean): Integer;
var
  Backup: string;
begin
  try
    var Files:= TakeBackLastChange(pFile, Backup);
    if pAsJson then
      Write(AnswerJson(pFile, 'undone', Backup, '', Files))
    else
      for var FileName in Files do
        Writeln('taken back: ', FileName);
    Result:= EXIT_OK;
  except
    on E: Exception do
    begin
      if pAsJson then
        Write(AnswerJson(pFile, 'failed', '', E.Message, nil));
      Result:= Fail(E.Message, EXIT_FAIL);
    end;
  end;
end;

function RunUndoChangeVerb: Integer;
begin
  var FileName:= '';
  var AsJson:= False;
  var I:= FIRST_ARG;
  while I <= ParamCount do
  begin
    var At:= IndexStr(ParamStr(I), UNDO_CHANGE_FLAG_NAMES);
    if (At < 0) and not MatchStr(ParamStr(I), ['-h', '/?']) then
    begin
      WriteCliError(CLI_ERR_UNKNOWN_FLAG, 'Unknown argument: ' + ParamStr(I), CommandLineWantsJson, 'flag', ParamStr(I));
      Exit(EXIT_UNKNOWN_FLAG);
    end;
    if (At < 0) or (TUndoChangeFlag(At) = ufHelp) then
    begin
      WriteVerbHelp(VERB_NAME);
      Exit(EXIT_OK);
    end;
    if TUndoChangeFlag(At) = ufJson then
      AsJson:= True
    else
    begin
      Inc(I);
      if (ParamStr(I) = '') or ParamStr(I).StartsWith('--') then
        Exit(Fail(ParamStr(I - 1) + ' needs a value', EXIT_USAGE));
      if TUndoChangeFlag(At) = ufIn then
        FileName:= ParamStr(I);
    end;
    Inc(I);
  end;
  if FileName = '' then
    Exit(Fail('name the file with --in', EXIT_USAGE));
  Result:= TakeBack(ExpandFileName(FileName), AsJson);
end;

end.
