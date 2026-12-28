unit DRagLint.CLI.FormatMethod;

{ drag-lint 2.12, lane FMT312: the `format-method` verb. Shows how one method would look, writes it only with --apply and takes a write back
  with --undo. DRagLint.Format.Method does the work. The accepted flags are in ONE table named FORMAT_METHOD_FLAG_NAMES, which the docs-sync
  guard (check 9) reads. }

interface

type
  /// <summary>The flags `format-method` accepts.</summary>
  TFormatMethodFlag = (ffIn, ffLine, ffQName, ffRange, ffFileName, ffIni, ffNoIni, ffApply, ffUndo, ffJson, ffBackupDir, ffFormatter, ffHelp, ffOutputEncoding);

const
  /// <summary>The spelling of each flag; the docs-sync guard reads this table as the verb's accepted-flag set.</summary>
  FORMAT_METHOD_FLAG_NAMES: array[TFormatMethodFlag] of string = ('--in', '--line', '--qname', '--range', '--file-name', '--ini', '--no-ini', '--apply', '--undo',
    '--json', '--backup-dir', '--formatter', '--help', '--output-encoding');

/// <summary>Runs the `format-method` verb from the process command line (ParamStr(2) onwards).</summary>
/// <returns>0 = shown, written, taken back, or the method has its form already; 1 = the method cannot be formatted, or nothing was
/// written; 2 = usage error; 3 = unknown flag.</returns>
function RunFormatMethodVerb: Integer;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.JSON,
  DRagLint.Core.CliError, // dl:unit DRagLint.Core.CliError accepted -- the unknown-flag text every verb uses
  DRagLint.Core.DirWalk,
  DRagLint.Core.JsonFile,
  DRagLint.CLI.HelpText,
  DRagLint.Format.Method,
  DRagLint.Format.Yadf;

const
  VERB_NAME = 'format-method';
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  EXIT_UNKNOWN_FLAG = 3;
  FIRST_ARG = 2; { ParamStr(1) is the verb }
  JSON_INDENT = 2;
  SCHEMA = 'format-method/1';
  RESULT_WORDS: array[TMethodFormatKind] of string = ('change', 'same', 'refused');
  RESULT_FAILED = 'failed';
  RESULT_UNDONE = 'undone';
  VALUE_FLAGS = [ffIn, ffLine, ffQName, ffRange, ffFileName, ffIni, ffBackupDir, ffFormatter, ffOutputEncoding];
  SELECTORS = [ffLine, ffQName, ffRange];
  USAGE_LINE = 'usage: drag-lint format-method --in <unit.pas> (--line <n> | --qname <TFoo.Bar> | --range <n>-<m> | --undo) [--apply] [--ini <yadf.ini> | --no-ini] ' +
    '[--file-name <unit.pas>] [--backup-dir <folder>] [--formatter <YADF2.exe>] [--json]';

type
  TVerbArgs = record
    Values: array[TFormatMethodFlag] of string;
    Given: set of TFormatMethodFlag;
    function UnitFile: string;
    function BackupFolder: string;
    function Request: TMethodFormatRequest;
  end;

function TVerbArgs.UnitFile: string;
begin
  Result:= ExpandFileName(Values[ffIn]);
end;

function TVerbArgs.BackupFolder: string;
begin
  Result:= if ffBackupDir in Given then ExpandFileName(Values[ffBackupDir]) else DefaultBackupFolder;
end;

function TVerbArgs.Request: TMethodFormatRequest;
begin
  Result:= Default(TMethodFormatRequest);
  Result.FileName:= UnitFile;
  Result.RealName:= Values[ffFileName];
  Result.Line:= StrToIntDef(Values[ffLine], 0);
  Result.QName:= Values[ffQName];
  Result.Range:= Values[ffRange];
  Result.IniFile:= if ffIni in Given then ExpandFileName(Values[ffIni]) else '';
  Result.OwnOptionsOnly:= ffNoIni in Given;
  Result.Formatter:= Values[ffFormatter];
end;

function Fail(const pWhy: string; pCode: Integer): Integer;
begin
  Writeln(ErrOutput, 'ERROR: ', VERB_NAME, ': ', pWhy);
  if pCode = EXIT_USAGE then
    Writeln(ErrOutput, '       ', USAGE_LINE);
  Flush(ErrOutput);
  Result:= pCode;
end;

{ ---------- the command line ---------- }

function FlagOf(const pTok: string; out pFlag: TFormatMethodFlag): Boolean;
begin
  var At:= IndexStr(pTok, FORMAT_METHOD_FLAG_NAMES);
  Result:= (At >= 0) or MatchStr(pTok, ['-h', '/?']);
  pFlag:= if At >= 0 then TFormatMethodFlag(At) else ffHelp;
end;

{ False with pError (and pBadFlag for an unknown flag) set. }
function ParseArgs(out pArgs: TVerbArgs; out pError, pBadFlag: string): Boolean;
begin
  pArgs:= Default(TVerbArgs);
  pError:= '';
  pBadFlag:= '';
  var I:= FIRST_ARG;
  while I <= ParamCount do
  begin
    var Tok:= ParamStr(I);
    Inc(I);
    var Flag: TFormatMethodFlag;
    if not FlagOf(Tok, Flag) then
    begin
      pBadFlag:= Tok;
      pError:= 'Unknown argument: ' + Tok;
      Exit(False);
    end;
    Include(pArgs.Given, Flag);
    if Flag not in VALUE_FLAGS then
      Continue;
    pArgs.Values[Flag]:= ParamStr(I);
    if (pArgs.Values[Flag] = '') or pArgs.Values[Flag].StartsWith('--') then
    begin
      pError:= Tok + ' needs a value';
      Exit(False);
    end;
    Inc(I);
  end;
  Result:= True;
end;

function CountOf(const pArgs: TVerbArgs): Integer;
begin
  Result:= 0;
  for var Flag in SELECTORS do
    if Flag in pArgs.Given then
      Inc(Result);
end;

{ '' when the flags fit together and the unit is there. }
function ArgsProblem(const pArgs: TVerbArgs): string;
begin
  if ffIn not in pArgs.Given then
    Exit('name the unit with --in');
  if not FileExists(pArgs.UnitFile) then
    Exit('there is no file ' + pArgs.UnitFile);
  if not IsPascalSource(pArgs.UnitFile) then
    Exit(pArgs.UnitFile + ' is no Pascal source (.pas, .dpr, .dpk, .inc, .pp, .lpr)');
  if ffUndo in pArgs.Given then
    Exit(if (SELECTORS + [ffApply]) * pArgs.Given = [] then '' else '--undo takes back the last write to the unit: it does not go with --apply, --line, --qname or --range');
  if CountOf(pArgs) <> 1 then
    Exit('say which method: one of --line, --qname and --range');
  if (ffLine in pArgs.Given) and (StrToIntDef(pArgs.Values[ffLine], 0) < 1) then
    Exit('--line needs a number from 1, not ' + pArgs.Values[ffLine]);
  if [ffIni, ffNoIni] <= pArgs.Given then
    Exit('--ini and --no-ini exclude each other');
  if (ffIni in pArgs.Given) and not FileExists(pArgs.Values[ffIni]) then
    Exit('there is no file ' + pArgs.Values[ffIni]);
  Result:= '';
end;

{ ---------- the output ---------- }

function AnswerJson(const pAnswer: TMethodFormatAnswer; const pBackup: string): string;
begin
  var Root:= TJSONObject.Create;
  try
    Root.AddPair('schema', SCHEMA).AddPair('file', pAnswer.FileName).AddPair('result', RESULT_WORDS[pAnswer.Kind]);
    Root.AddPair('applied', TJSONBool.Create(pBackup <> '')).AddPair('backup', pBackup);
    Root.AddPair('line_start', TJSONNumber.Create(pAnswer.LineStart)).AddPair('line_end', TJSONNumber.Create(pAnswer.LineEnd));
    Root.AddPair('start', TJSONNumber.Create(pAnswer.StartByte)).AddPair('end', TJSONNumber.Create(pAnswer.EndByte));
    Root.AddPair('before', pAnswer.Before).AddPair('after', pAnswer.After);
    Root.AddPair('reason', pAnswer.Reason).AddPair('message', pAnswer.Message);
    Result:= JsonDocText(Root, JSON_INDENT) + sLineBreak;
  finally
    Root.Free;
  end;
end;

{ An answer without a method: a write taken back, or a failure. }
function ShortJson(const pFile, pResult, pBackup, pMessage: string): string;
begin
  var Root:= TJSONObject.Create;
  try
    Root.AddPair('schema', SCHEMA).AddPair('file', pFile).AddPair('result', pResult).AddPair('backup', pBackup).AddPair('message', pMessage);
    Result:= JsonDocText(Root, JSON_INDENT) + sLineBreak;
  finally
    Root.Free;
  end;
end;

function AnswerText(const pAnswer: TMethodFormatAnswer; const pBackup: string): string;
begin
  var Place:= Format('%s, lines %d to %d', [pAnswer.FileName, pAnswer.LineStart, pAnswer.LineEnd]);
  if pAnswer.Kind = mfRefused then
    Exit(Format('not formatted: %s'#13#10'reason: %s', [pAnswer.Message, pAnswer.Reason]) + sLineBreak);
  if pAnswer.Kind = mfSame then
    Exit('nothing to change: ' + Place + sLineBreak);
  if pBackup <> '' then
    Exit(Format('formatted: %s'#13#10'backup: %s'#13#10'Take it back with: drag-lint format-method --in "%s" --undo', [Place, pBackup, pAnswer.FileName]) + sLineBreak);
  Result:= Place + sLineBreak + TYadfFormatter.SimpleDiff(pAnswer.Before, pAnswer.After, ExtractFileName(pAnswer.FileName)) + sLineBreak +
    'preview: nothing written (add --apply to write)' + sLineBreak;
end;

function TakeBack(const pArgs: TVerbArgs): string;
begin
  var Backup:= UndoMethodFormat(pArgs.UnitFile, pArgs.BackupFolder);
  Result:= if ffJson in pArgs.Given then ShortJson(pArgs.UnitFile, RESULT_UNDONE, Backup, '')
    else Format('taken back: %s is again as in %s', [pArgs.UnitFile, Backup]) + sLineBreak;
end;

function Execute(const pArgs: TVerbArgs): Integer;
begin
  Result:= EXIT_OK;
  try
    if ffUndo in pArgs.Given then
    begin
      Write(TakeBack(pArgs));
      Exit;
    end;
    var Answer:= AskMethodFormat(pArgs.Request);
    var Backup:= '';
    if (ffApply in pArgs.Given) and (Answer.Kind = mfChange) then
      Backup:= ApplyMethodFormat(Answer, pArgs.BackupFolder);
    Write(if ffJson in pArgs.Given then AnswerJson(Answer, Backup) else AnswerText(Answer, Backup));
    if Answer.Kind = mfRefused then
      Result:= EXIT_FAIL;
  except
    on E: Exception do
    begin
      if ffJson in pArgs.Given then
        Write(ShortJson(pArgs.UnitFile, RESULT_FAILED, '', E.Message));
      Result:= Fail(E.Message, EXIT_FAIL);
    end;
  end;
end;

function RunFormatMethodVerb: Integer;
var
  Args: TVerbArgs;
  Error, BadFlag: string;
begin
  if not ParseArgs(Args, Error, BadFlag) then
  begin
    if BadFlag = '' then
      Exit(Fail(Error, EXIT_USAGE));
    WriteCliError(CLI_ERR_UNKNOWN_FLAG, Error, CommandLineWantsJson, 'flag', BadFlag);
    Exit(EXIT_UNKNOWN_FLAG);
  end;
  if ffHelp in Args.Given then
  begin
    WriteVerbHelp(VERB_NAME);
    Exit(EXIT_OK);
  end;
  Error:= ArgsProblem(Args);
  if Error <> '' then
    Exit(Fail(Error, EXIT_USAGE));
  Result:= Execute(Args);
end;

end.
