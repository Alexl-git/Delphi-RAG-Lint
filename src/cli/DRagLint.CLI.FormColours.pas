unit DRagLint.CLI.FormColours;

{ drag-lint 2.11, lane STYLE311: the `form-colours` verb. Reads its flags, asks DRagLint.Refactor.ColourRepair for the plan, prints it, and
  writes forms and units only with --apply. The accepted flags are in ONE table named FORM_COLOURS_FLAG_NAMES, which the docs-sync
  guard (check 9) reads. }

interface

type
  /// <summary>The flags `form-colours` accepts.</summary>
  TFormColoursFlag = (fcDb, fcProject, fcLibraryDb, fcForm, fcCode, fcAll, fcApply, fcUndo, fcJson, fcPreviewJson, fcOutput, fcHelp, fcOutputEncoding);

const
  /// <summary>The spelling of each flag; the docs-sync guard reads this table as the verb's accepted-flag set.</summary>
  FORM_COLOURS_FLAG_NAMES: array[TFormColoursFlag] of string = ('--db', '--project', '--library-db', '--form', '--code', '--all', '--apply', '--undo', '--json',
    '--preview-json', '--output', '--help', '--output-encoding');

/// <summary>Runs the `form-colours` verb from the process command line (ParamStr(2) onwards).</summary>
/// <returns>0 = the plan was printed, applied or taken back; 1 = nothing was written because a file is held, changed or cannot be
/// written safely; 2 = usage error, no index or a refused --preview-json; 3 = unknown flag. The command line makes 2 of the 0 when a form was
/// not read to its end (NameFormGaps).</returns>
function RunFormColoursVerb: Integer;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.JSON,
  DRagLint.Core.CliError, // dl:unit DRagLint.Core.CliError accepted -- the unknown-flag text every verb uses
  DRagLint.Core.DirWalk,
  DRagLint.Core.JsonFile,
  DRagLint.CLI.FormProject,
  DRagLint.CLI.HelpText,
  DRagLint.Refactor.ColourRepair, // dl:unit DRagLint.Refactor.ColourRepair accepted -- the names of the reasons belong to the plan
  DRagLint.Refactor.ColourRepairApply,
  DRagLint.Refactor.Preview,
  DRagLint.Report.FormSource;

const
  VERB_NAME = 'form-colours';
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  EXIT_UNKNOWN_FLAG = 3;
  FIRST_ARG = 2; { ParamStr(1) is the verb }
  JSON_INDENT = 2;
  SCHEMA = 'form-colours/1';
  JOURNAL_EXTENSION = '.form-colours-undo.json';
  REFUSE_BLOCKED = 'plan-blocked';
  VALUE_FLAGS = [fcDb, fcProject, fcLibraryDb, fcForm, fcOutput, fcOutputEncoding];
  USAGE_LINE = 'usage: drag-lint form-colours (--project <x.dproj> | --db <file.sqlite>) [--library-db <file.sqlite>] [--form <x.dfm[;y.dfm]>] [--code] [--all] ' +
    '[--apply | --undo] [--json | --preview-json] [--output <file>]';

type
  TColourArgs = record
    Values: array[TFormColoursFlag] of string;
    Given: set of TFormColoursFlag;
    Home: TFormProject;
    function Journal: string;
  end;

  { what a run did }
  TRunResult = record
    Items: TArray<TColourItem>;
    { control classes of which nothing is known }
    Unknown: TArray<string>;
    Gaps: TArray<TFormGap>;
    Backups: TArray<string>;
    function Changed: Integer;
    function Applied: Boolean;
  end;

function TColourArgs.Journal: string;
begin
  Result:= Home.DbPath + JOURNAL_EXTENSION;
end;

function TRunResult.Changed: Integer;
begin
  Result:= 0;
  for var Item in Items do
    if Item.Changes then
      Inc(Result);
end;

function TRunResult.Applied: Boolean;
begin
  Result:= Backups <> nil;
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

function FlagOf(const pTok: string; out pFlag: TFormColoursFlag): Boolean;
begin
  var At:= IndexStr(pTok, FORM_COLOURS_FLAG_NAMES);
  Result:= (At >= 0) or MatchStr(pTok, ['-h', '/?']);
  pFlag:= if At >= 0 then TFormColoursFlag(At) else fcHelp;
end;

{ False with pError (and pBadFlag for an unknown flag) set. }
function ParseArgs(out pArgs: TColourArgs; out pError, pBadFlag: string): Boolean;
begin
  pArgs:= Default(TColourArgs);
  pError:= '';
  pBadFlag:= '';
  var I:= FIRST_ARG;
  while I <= ParamCount do
  begin
    var Tok:= ParamStr(I);
    Inc(I);
    var Flag: TFormColoursFlag;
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

{ '' when the flags fit together and the index is there. }
function ArgsProblem(var pArgs: TColourArgs): string;
begin
  if [fcApply, fcUndo] <= pArgs.Given then
    Exit('--apply and --undo exclude each other');
  if [fcPreviewJson, fcJson] <= pArgs.Given then
    Exit('--preview-json does not go with --json');
  if (fcPreviewJson in pArgs.Given) and ([fcApply, fcUndo] * pArgs.Given <> []) then
    Exit('--preview-json shows what would be written: it does not go with --apply or --undo');
  if (fcUndo in pArgs.Given) and ([fcForm, fcCode] * pArgs.Given <> []) then
    Exit('--undo takes back the whole last run: it does not go with --form or --code');
  pArgs.Home.Db:= pArgs.Values[fcDb];
  pArgs.Home.Project:= pArgs.Values[fcProject];
  pArgs.Home.LibraryDb:= pArgs.Values[fcLibraryDb];
  Result:= pArgs.Home.Locate;
end;

{ ---------- the output ---------- }

function ItemText(const pItem: TColourItem): string;
begin
  Result:= Format('  line %d  %s.%s: %s', [pItem.Line, pItem.Control, pItem.Prop, pItem.OldValue]) + if pItem.Changes then ' -> ' + pItem.NewValue else '  STAYS: ' + pItem.Sentence;
end;

{ Every change; what stays as numbers, one line each with --all. }
function PlanText(const pArgs: TColourArgs; const pRun: TRunResult): string;
var
  Stays: array[TColourObstacle] of Integer;
begin
  FillChar(Stays, SizeOf(Stays), 0);
  var Text:= TStringBuilder.Create;
  try
    Text.AppendFormat('%s: %s', [VERB_NAME, pArgs.Home.Source]).AppendLine;
    Text.AppendFormat('fixed colours: %d, %d become a colour of Windows, %d stay', [Length(pRun.Items), pRun.Changed, Length(pRun.Items) - pRun.Changed]).AppendLine;
    var Path:= '';
    for var Item in pRun.Items do
    begin
      if not Item.Changes then
        Inc(Stays[Item.Obstacle]);
      if not Item.Changes and (fcAll not in pArgs.Given) then
        Continue;
      if Path <> Item.Path then
        Text.AppendLine.AppendLine(Item.Path);
      Path:= Item.Path;
      Text.AppendLine(ItemText(Item));
    end;
    Text.AppendLine;
    for var Obstacle:= Succ(coNone) to High(TColourObstacle) do
      if Stays[Obstacle] > 0 then
        Text.AppendFormat('stays, %s: %d', [COLOUR_OBSTACLES[Obstacle], Stays[Obstacle]]).AppendLine;
    for var Gap in pRun.Gaps do
      Text.AppendFormat('%s: %s', [Gap.Path, Gap.Reason]).AppendLine;
    for var Backup in pRun.Backups do
      Text.Append('backup: ').AppendLine(Backup);
    if pRun.Unknown <> nil then
      Text.AppendFormat('not known, and their own colours and a form they lie on stay: %s', [string.Join(', ', pRun.Unknown)]).AppendLine;
    if (pRun.Changed = 0) and (fcApply in pArgs.Given) then
      Text.AppendLine('nothing to change: no file written')
    else if pRun.Changed = 0 then
      Text.AppendLine('preview: nothing to change (--all lists what stays, with the reason)')
    else if pRun.Applied then
      Text.AppendFormat('applied: %d file(s) written. Take it back with --undo.', [Length(pRun.Backups)]).AppendLine
    else
      Text.AppendLine('preview: nothing written (add --apply to write; --all lists what stays, with the reason)');
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

function ItemJson(const pItem: TColourItem): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('file', pItem.Path).AddPair('line', TJSONNumber.Create(pItem.Line)).AddPair('control', pItem.Control).AddPair('property', pItem.Prop);
  Result.AddPair('old', pItem.OldValue).AddPair('new', pItem.NewValue).AddPair('changes', TJSONBool.Create(pItem.Changes));
  Result.AddPair('reason', COLOUR_OBSTACLES[pItem.Obstacle]).AddPair('sentence', pItem.Sentence);
end;

function PlanJson(const pArgs: TColourArgs; const pRun: TRunResult): string;
begin
  var Root:= TJSONObject.Create;
  try
    Root.AddPair('schema', SCHEMA).AddPair('source', pArgs.Home.Source).AddPair('applied', TJSONBool.Create(pRun.Applied));
    Root.AddPair('colours', TJSONNumber.Create(Length(pRun.Items))).AddPair('changed', TJSONNumber.Create(pRun.Changed));
    var Items:= TJSONArray.Create;
    var Backups:= TJSONArray.Create;
    Root.AddPair('items', Items).AddPair('backups', Backups);
    var Unknown:= TJSONArray.Create;
    Root.AddPair('unknown_classes', Unknown);
    for var Name in pRun.Unknown do
      Unknown.Add(Name);
    AddGapsToJson(Root, pRun.Gaps);
    for var Item in pRun.Items do
      Items.AddElement(ItemJson(Item));
    for var Backup in pRun.Backups do
      Backups.Add(Backup);
    Result:= JsonDocText(Root, JSON_INDENT) + sLineBreak;
  finally
    Root.Free;
  end;
end;

{ The changed lines, made from the bytes --apply would write. }
function PreviewText(const pArgs: TColourArgs; const pRun: TRunResult; out pExit: Integer): string;
begin
  var Preview:= TRefactorPreview.Make(VERB_NAME, pArgs.Home.Source, PreviewApplyCmdOfProcess);
  try
    for var Output in ColourOutputs(pRun.Items) do
      PreviewAddRewrite(Preview, Output.FileName, Output.NewBytes);
  except
    on E: EColourWrite do
      Preview.Refuse(REFUSE_BLOCKED, E.Message);
  end;
  pExit:= Preview.ExitCode;
  Result:= Preview.ToJson + sLineBreak;
end;

procedure Put(const pArgs: TColourArgs; const pText, pSummary: string);
begin
  if fcOutput not in pArgs.Given then
  begin
    Write(pText);
    Exit;
  end;
  var Target:= ExpandFileName(pArgs.Values[fcOutput]);
  CreateFolderIfMissing(ExtractFilePath(Target));
  TFile.WriteAllBytes(Target, TEncoding.UTF8.GetBytes(pText));
  Writeln(VERB_NAME, ': ', pSummary, ' -> ', Target);
end;

procedure TakeBack(const pArgs: TColourArgs);
begin
  var Files:= UndoColours(pArgs.Journal);
  var Text:= Format('%s: %d file(s) have their old content again%s  %s%s', [VERB_NAME, Length(Files), sLineBreak, string.Join(sLineBreak + '  ', Files), sLineBreak]);
  if fcJson in pArgs.Given then
  begin
    var Root:= TJSONObject.Create;
    try
      var Names:= TJSONArray.Create;
      Root.AddPair('schema', SCHEMA).AddPair('undone', Names);
      for var Name in Files do
        Names.Add(Name);
      Text:= JsonDocText(Root, JSON_INDENT) + sLineBreak;
    finally
      Root.Free;
    end;
  end;
  Put(pArgs, Text, 'taken back');
end;

function Execute(var pArgs: TColourArgs): Integer;
begin
  Result:= EXIT_OK;
  try
    if fcUndo in pArgs.Given then
    begin
      TakeBack(pArgs);
      Exit;
    end;
    pArgs.Home.KnowsStandard:= True;
    if not pArgs.Home.Open then
      Exit(EXIT_USAGE);
    var Scope: TColourScope;
    Scope.Only:= pArgs.Values[fcForm];
    Scope.Code:= fcCode in pArgs.Given;
    Scope.IsOurs:= pArgs.Home.OwnFiles();
    var Run:= Default(TRunResult);
    Run.Items:= PlanColourRepair(pArgs.Home.Ctx, Scope, Run.Unknown, Run.Gaps);
    if (fcForm in pArgs.Given) and (Run.Items = nil) and (Run.Gaps = nil) then
      Writeln(ErrOutput, 'note: no form named ', pArgs.Values[fcForm], ' with a fixed colour');
    if fcApply in pArgs.Given then
      Run.Backups:= ApplyColours(Run.Items, pArgs.Journal);
    Put(pArgs, if fcPreviewJson in pArgs.Given then PreviewText(pArgs, Run, Result) else if fcJson in pArgs.Given then PlanJson(pArgs, Run) else PlanText(pArgs, Run),
      Format('%d fixed colour(s), %d changed', [Length(Run.Items), Run.Changed]));
  except
    on E: Exception do
      Result:= Fail(E.Message, EXIT_FAIL);
  end;
end;

function RunFormColoursVerb: Integer;
var
  Args: TColourArgs;
  Error, BadFlag: string;
begin
  if not ParseArgs(Args, Error, BadFlag) then
  begin
    if BadFlag = '' then
      Exit(Fail(Error, EXIT_USAGE));
    WriteCliError(CLI_ERR_UNKNOWN_FLAG, Error, CommandLineWantsJson, 'flag', BadFlag);
    Exit(EXIT_UNKNOWN_FLAG);
  end;
  if fcHelp in Args.Given then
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
