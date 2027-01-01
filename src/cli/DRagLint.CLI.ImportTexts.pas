unit DRagLint.CLI.ImportTexts;

{ drag-lint 2.18, translation helper, step two (lane TRANSSTEP2): the verbs `import-texts` and `check-texts`. The import shows what it would do
  and writes the file of one language only with --apply; nothing else is ever written, and nothing is sent anywhere. No index. The accepted
  flags are in one table for each verb, which the docs-sync guard reads. }

interface

type
  /// <summary>The flags `import-texts` accepts.</summary>
  TImportTextsFlag = (itfProject, itfLanguage, itfFrom, itfRepo, itfApply, itfReport, itfClearEmpty, itfRemoveGone, itfUndo, itfHelp,
    itfOutputEncoding);
  /// <summary>The flags `check-texts` accepts.</summary>
  TCheckTextsFlag = (ctfProject, ctfLanguage, ctfRepo, ctfHelp, ctfOutputEncoding);

const
  /// <summary>The spelling of each flag of `import-texts`.</summary>
  IMPORT_TEXTS_FLAG_NAMES: array[TImportTextsFlag] of string = ('--project', '--language', '--from', '--repo', '--apply', '--report',
    '--clear-empty', '--remove-gone', '--undo', '--help', '--output-encoding');
  /// <summary>The spelling of each flag of `check-texts`.</summary>
  CHECK_TEXTS_FLAG_NAMES: array[TCheckTextsFlag] of string = ('--project', '--language', '--repo', '--help', '--output-encoding');

/// <summary>Runs the `import-texts` verb from the process command line (ParamStr(2) onwards).</summary>
/// <returns>0 = every translation can be taken, or was; 1 = rows are refused, or the translations cannot be written; 2 = usage error, or the
/// table cannot be read; 3 = unknown flag. The command line turns 0 into 2 when a source file was not read to its end.</returns>
function RunImportTextsVerb: Integer;

/// <summary>Runs the `check-texts` verb from the process command line (ParamStr(2) onwards).</summary>
/// <returns>0 = every text for the user has a valid translation; 1 = some are new, out of date or only offered, or the translations cannot be
/// read; 2 = usage error; 3 = unknown flag. The command line turns 0 into 2 when a source file was not read to its end.</returns>
function RunCheckTextsVerb: Integer;

implementation

uses
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  DRagLint.CLI.HelpText,
  DRagLint.CLI.TextsRun,
  DRagLint.Core.CliError, // dl:unit DRagLint.Core.CliError accepted -- the shared answer to an unknown flag
  DRagLint.Core.CmdArgs,
  DRagLint.Report.Texts,
  DRagLint.Report.TextsImport,
  DRagLint.Report.TextsMatch,
  DRagLint.Report.TextsSecret,
  DRagLint.Report.TextsStore,
  DRagLint.Report.TextsTable;

const
  IMPORT_VERB = 'import-texts';
  CHECK_VERB = 'check-texts';
  EXIT_OK = 0;
  EXIT_OPEN = 1;
  EXIT_USAGE = 2;
  EXIT_UNKNOWN_FLAG = 3;
  FIRST_ARG = 2; { ParamStr(1) is the verb }
  IMPORT_USAGE = 'usage: drag-lint import-texts --project <x.dproj|x.dpr|x.dpk> --language <code> (--from <table.csv> | --undo) [--repo <repository>] ' +
    '[--report <file.csv>] [--clear-empty] [--remove-gone] [--apply]';
  CHECK_USAGE = 'usage: drag-lint check-texts --project <x.dproj|x.dpr|x.dpk> --language <code> [--repo <repository>]';
  VALUE_FLAGS: array[0..5] of string = ('--project', '--language', '--from', '--repo', '--report', '--output-encoding');
  REPORT_HEAD: array[0..5] of string = ('row', 'result', 'reason', 'key', 'text', 'translation');

type
  { The parsed command line of one run of either verb. }
  TTextsArgs = record
    Verb: string;
    Usage: string;
    Asked: TTextProgram;
    Table: string;
    Report: string;
    Options: TImportOptions;
    DoApply: Boolean;
    DoUndo: Boolean;
    ShowHelp: Boolean;
  end;

function Usage(const pArgs: TTextsArgs; const pWhy: string): Integer;
begin
  Writeln(ErrOutput, 'ERROR: ', pArgs.Verb, ': ', pWhy);
  Writeln(ErrOutput, '       ', pArgs.Usage);
  Flush(ErrOutput);
  Result:= EXIT_USAGE;
end;

procedure SetFlag(const pFlag, pValue: string; var pArgs: TTextsArgs);
begin
  if pFlag = '--project' then
    pArgs.Asked.Project:= ExpandFileName(pValue)
  else if pFlag = '--language' then
    pArgs.Asked.Language:= pValue
  else if pFlag = '--repo' then
    pArgs.Asked.Repo:= ExpandFileName(pValue)
  else if pFlag = '--from' then
    pArgs.Table:= ExpandFileName(pValue)
  else if pFlag = '--report' then
    pArgs.Report:= ExpandFileName(pValue);
  pArgs.DoApply:= pArgs.DoApply or (pFlag = '--apply');
  pArgs.DoUndo:= pArgs.DoUndo or (pFlag = '--undo');
  pArgs.ShowHelp:= pArgs.ShowHelp or (pFlag = '--help');
  pArgs.Options.ClearEmpty:= pArgs.Options.ClearEmpty or (pFlag = '--clear-empty');
  pArgs.Options.RemoveGone:= pArgs.Options.RemoveGone or (pFlag = '--remove-gone');
end;

{ False with pError (and pBadFlag for an unknown flag) set. }
function ParseArgs(const pNames: array of string; var pArgs: TTextsArgs; out pError, pBadFlag: string): Boolean;
begin
  pError:= '';
  pBadFlag:= '';
  var I:= FIRST_ARG;
  while I <= ParamCount do
  begin
    var Flag:= if MatchStr(ParamStr(I), ['-h', '/?']) then '--help' else ParamStr(I);
    if not MatchStr(Flag, pNames) then
    begin
      pBadFlag:= Flag;
      Exit(False);
    end;
    var Value:= '';
    if MatchStr(Flag, VALUE_FLAGS) then
    begin
      Inc(I);
      Value:= ParamStr(I);
      if (Value = '') or Value.StartsWith('--') then
      begin
        pError:= Flag + ' needs a value';
        Exit(False);
      end;
    end;
    SetFlag(Flag, Value, pArgs);
    Inc(I);
  end;
  Result:= True;
end;

{ One text on one line of the answer. }
function OneLine(const pText: string): string;
begin
  Result:= '"' + pText.Replace(#13#10, ' | ').Replace(#10, ' | ').Replace(#13, ' | ') + '"';
end;

{ ---------- import-texts ---------- }

function ImportProblem(const pArgs: TTextsArgs): string;
begin
  Result:= ProgramProblem(pArgs.Asked);
  if Result <> '' then
    Exit;
  if pArgs.Asked.Language = '' then
    Result:= '--language is missing'
  else if (pArgs.Table = '') = not pArgs.DoUndo then
    Result:= 'give --from <table.csv> or --undo, one of them'
  else if (pArgs.Table <> '') and not FileExists(pArgs.Table) then
    Result:= 'table not found: ' + pArgs.Table
  else if pArgs.DoUndo and (pArgs.Options.ClearEmpty or pArgs.Options.RemoveGone or (pArgs.Report <> '')) then
    Result:= '--undo goes with --apply only';
end;

{ What a row says besides being taken: the refusal, or the warnings. }
function RowRemarks(const pRow: TImportRow): TArray<string>;
begin
  if pRow.Outcome = ioRefused then
    Result:= [pRow.Reason]
  else if pRow.Outcome = ioTaken then
    Result:= pRow.Warnings
  else
    Result:= nil;
end;

procedure PrintRows(const pPlan: TImportPlan);
begin
  for var Row in pPlan.Rows do
    for var Remark in RowRemarks(Row) do
    begin
      Writeln(Format('row %d %s: %s', [Row.RowNo, if Row.Outcome = ioRefused then 'REFUSED' else 'warning', Remark]));
      Writeln('    key          ', Row.Key);
      if Row.Source <> '' then
        Writeln('    text         ', OneLine(Row.Source));
      Writeln('    translation  ', OneLine(Row.Translation));
    end;
end;

function ReportTable(const pPlan: TImportPlan): string;
begin
  var Lines: TArray<TArray<string>>:= nil;
  for var Row in pPlan.Rows do
    for var Remark in RowRemarks(Row) do
    begin
      var Cells: TArray<string>:= [Row.RowNo.ToString, if Row.Outcome = ioRefused then 'refused' else 'warning', Remark, Row.Key,
        SafeForSheet(Row.Source), SafeForSheet(Row.Translation)];
      Lines:= Lines + [Cells];
    end;
  Result:= SheetOf(REPORT_HEAD, Lines, ',');
end;

procedure PrintSum(const pPlan: TImportPlan; const pArgs: TTextsArgs; const pWhere: string);
begin
  Writeln(Format('%s: %d translation(s) %s, %d refused, %d there already, %d without a translation, %d not confirmed', [IMPORT_VERB,
    pPlan.Count(ioTaken), if pArgs.DoApply then 'taken' else 'can be taken', pPlan.Count(ioRefused), pPlan.Count(ioUnchanged), pPlan.Count(ioEmpty),
    pPlan.Count(ioWaiting)]));
  if pPlan.Count(ioWaiting) > 0 then
    Writeln('  not confirmed: an old or offered translation came back as it was. Change it, or write ok into the column state_', pArgs.Asked.Language);
  if pPlan.Moved > 0 then
    Writeln(Format('  %d translation(s) follow a renamed text', [pPlan.Moved]));
  if pPlan.Count(ioCleared) + pPlan.Removed > 0 then
    Writeln(Format('  deleted: %d empty in the table, %d whose text is gone', [pPlan.Count(ioCleared), pPlan.Removed]));
  if pPlan.Count(ioTaken) + pPlan.Count(ioCleared) + pPlan.Moved + pPlan.Removed = 0 then
    Writeln('  there is nothing to write')
  else
    Writeln(if pArgs.DoApply then '  written: ' + pWhere else '  nothing is written yet: add --apply to write ' + pWhere);
end;

function UndoImport(const pRun: TTextRun; const pArgs: TTextsArgs): Integer;
begin
  var Why:= pRun.Kept.UndoProblem;
  if Why <> '' then
    raise ETranslationStore.Create(Why);
  if pArgs.DoApply then
    pRun.Kept.Undo;
  Writeln(IMPORT_VERB, ': ', if pArgs.DoApply then 'the last import is undone: ' else 'the last import can be undone, add --apply: ', pRun.Kept.Where);
  Result:= EXIT_OK;
end;

function ImportTable(const pRun: TTextRun; const pArgs: TTextsArgs): Integer;
begin
  if (pArgs.Report <> '') and (pRun.Owns(pArgs.Report) or SameText(pArgs.Report, pArgs.Table)) then
    Exit(Usage(pArgs, '--report names a file this command reads: ' + pArgs.Report));
  var Table:= ReadTextTable(TFile.ReadAllBytes(pArgs.Table), pArgs.Asked.Language);
  pRun.Read;
  var Plan:= PlanImport(pRun.Texts.Items.ToArray, pRun.Known, pRun.Matches, Table, pArgs.Options);
  var HasChange:= Plan.Count(ioTaken) + Plan.Count(ioCleared) + Plan.Moved + Plan.Removed > 0;
  if pArgs.Report <> '' then
    WriteSheet(pArgs.Report, ReportTable(Plan));
  if pArgs.DoApply and HasChange then
    pRun.Kept.Save(Plan.Entries);
  PrintRows(Plan);
  PrintSum(Plan, pArgs, pRun.Kept.Where);
  if pArgs.Asked.Repo = '' then
    Writeln('  without --repo a text of the field repository is not found');
  Result:= if Plan.Count(ioRefused) > 0 then EXIT_OPEN else EXIT_OK;
end;

{ ---------- check-texts ---------- }

function CheckProblem(const pArgs: TTextsArgs): string;
begin
  Result:= ProgramProblem(pArgs.Asked);
  if (Result = '') and (pArgs.Asked.Language = '') then
    Result:= '--language is missing';
end;

{ One text with what is known about it. The kept file can have been changed by hand, so its words are checked too. }
procedure PrintText(const pSecrets: TTextSecrets; const pWhat, pKey, pText: string; const pKnown: TTranslation);
begin
  Writeln(pWhat, '  ', pSecrets.Clean(pKey));
  if pText <> '' then
    Writeln('    text         ', OneLine(pText));
  if TextHash(pKnown.Source) <> TextHash(pText) then
    Writeln('    was          ', OneLine(pSecrets.Clean(pKnown.Source)));
  Writeln('    translation  ', OneLine(pSecrets.Clean(pKnown.Text)));
end;

function CheckTexts(const pRun: TTextRun): Integer;
const
  WORDS: array[TTranslationState] of string = ('new', 'valid', 'OUTDATED', 'RENAMED', 'OFFERED');
var
  Counts: array[TTranslationState] of Integer;
begin
  pRun.Read;
  FillChar(Counts, SizeOf(Counts), 0);
  for var I:= 0 to pRun.Texts.Items.Count - 1 do
  begin
    var Text:= pRun.Texts.Items[I];
    var Match:= pRun.Matches.Texts[I];
    if (Text.NoText <> '') and (Match.State in [tsNew, tsOffered]) then
      Continue; { nobody has to translate it }
    Inc(Counts[Match.State]);
    if not (Match.State in [tsNew, tsValid]) then
      PrintText(pRun.Secrets, WORDS[Match.State], Text.Key, Text.Text, pRun.Known[Match.Known]);
  end;
  for var I in pRun.Matches.Gone do
    PrintText(pRun.Secrets, 'GONE', pRun.Known[I].Key, '', pRun.Known[I]);
  if not pRun.Kept.Exists then
    Writeln(CHECK_VERB, ': there are no translations yet: ', pRun.Kept.Where);
  Writeln(Format('%s: %d valid, %d renamed, %d new, %d outdated, %d offered, %d gone, %d not seen', [CHECK_VERB, Counts[tsValid], Counts[tsMoved],
    Counts[tsNew], Counts[tsOutdated], Counts[tsOffered], Length(pRun.Matches.Gone), Length(pRun.Matches.NotSeen)]));
  if pRun.Matches.NotSeen <> nil then
    Writeln('  not seen: texts of the repository without --repo, or of a file that was not read to its end');
  Result:= if Counts[tsNew] + Counts[tsOutdated] + Counts[tsOffered] > 0 then EXIT_OPEN else EXIT_OK;
end;

{ ---------- both ---------- }

function Execute(const pArgs: TTextsArgs): Integer;
begin
  Result:= EXIT_OPEN;
  try
    var Run:= TTextRun.Create(pArgs.Asked);
    try
      if pArgs.Verb = CHECK_VERB then
        Result:= CheckTexts(Run)
      else if pArgs.DoUndo then
        Result:= UndoImport(Run, pArgs)
      else
        Result:= ImportTable(Run, pArgs);
    finally
      Run.Free;
    end;
  except
    on E: ETextTable do
    begin
      Writeln(ErrOutput, 'ERROR: ', pArgs.Verb, ': ', pArgs.Table, ': ', E.Message);
      Result:= EXIT_USAGE;
    end;
    on E: Exception do
      Writeln(ErrOutput, 'ERROR: ', pArgs.Verb, ': ', E.Message);
  end;
  Flush(ErrOutput);
end;

function RunVerb(const pNames: array of string; var pArgs: TTextsArgs): Integer;
var
  Error, BadFlag: string;
begin
  if not ParseArgs(pNames, pArgs, Error, BadFlag) then
  begin
    if BadFlag = '' then
      Exit(Usage(pArgs, Error));
    WriteUnknownOption(BadFlag);
    Exit(EXIT_UNKNOWN_FLAG);
  end;
  if pArgs.ShowHelp then
  begin
    WriteVerbHelp(pArgs.Verb);
    Exit(EXIT_OK);
  end;
  Error:= if pArgs.Verb = CHECK_VERB then CheckProblem(pArgs) else ImportProblem(pArgs);
  Result:= if Error <> '' then Usage(pArgs, Error) else Execute(pArgs);
end;

function RunImportTextsVerb: Integer;
begin
  var Args:= Default(TTextsArgs);
  Args.Verb:= IMPORT_VERB;
  Args.Usage:= IMPORT_USAGE;
  Result:= RunVerb(IMPORT_TEXTS_FLAG_NAMES, Args);
end;

function RunCheckTextsVerb: Integer;
begin
  var Args:= Default(TTextsArgs);
  Args.Verb:= CHECK_VERB;
  Args.Usage:= CHECK_USAGE;
  Result:= RunVerb(CHECK_TEXTS_FLAG_NAMES, Args);
end;

end.
