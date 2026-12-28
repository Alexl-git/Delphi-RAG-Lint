unit DRagLint.CLI.FormRealign;

{ drag-lint 2.10 -- Form Check, lane FORM-V14: the `form-realign` verb. Reads its flags, asks DRagLint.Refactor.FormRealignProject for
  the plans, prints them, and writes the forms only with --apply. Parses its own flags; the accepted ones are in ONE table named
  FORM_REALIGN_FLAG_NAMES, which the docs-sync guard (check 9) reads. }

interface

type
  /// <summary>The flags `form-realign` accepts.</summary>
  TFormRealignFlag = (rfDb, rfProject, rfLibraryDb, rfForm, rfMaxWidth, rfMaxHeight, rfApply, rfUndo, rfJson, rfPreviewJson, rfHtml, rfOutput, rfHelp, rfOutputEncoding);

const
  /// <summary>The spelling of each flag; the docs-sync guard reads this table as the verb's accepted-flag set.</summary>
  FORM_REALIGN_FLAG_NAMES: array[TFormRealignFlag] of string = ('--db', '--project', '--library-db', '--form', '--max-client-width', '--max-client-height',
    '--apply', '--undo', '--json', '--preview-json', '--html', '--output', '--help', '--output-encoding');

/// <summary>Runs the `form-realign` verb from the process command line (ParamStr(2) onwards).</summary>
/// <returns>0 = the plan was printed, applied or taken back, also when findings are refused; 1 = nothing was written because a file is
/// held, changed or cannot be written safely; 2 = usage error, no index or a refused --preview-json; 3 = unknown flag. The command line
/// makes 2 of the 0 when a form was not read to its end (NameFormGaps).</returns>
function RunFormRealignVerb: Integer;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.JSON,
  System.Generics.Collections,
  DRagLint.Core.CliError, // dl:unit DRagLint.Core.CliError accepted -- the unknown-flag text every verb uses
  DRagLint.Core.DirWalk,
  DRagLint.Core.Interfaces,
  DRagLint.Core.JsonFile,
  DRagLint.Index.Manifest,
  DRagLint.Project.OwnRoots,
  DRagLint.CLI.Common,
  DRagLint.CLI.HelpText,
  DRagLint.CLI.Support,
  DRagLint.Refactor.FormRealign,  // dl:unit DRagLint.Refactor.FormRealign accepted -- the names of these constants belong to that unit
  DRagLint.Refactor.FormRealignApply,
  DRagLint.Refactor.FormRealignProject,
  DRagLint.Refactor.Preview,
  DRagLint.Report.FormRealignHtml,
  DRagLint.Report.FormSource,
  DRagLint.V151.Api;

const
  VERB_NAME = 'form-realign';
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  EXIT_UNKNOWN_FLAG = 3;
  FIRST_ARG = 2; { ParamStr(1) is the verb }
  JSON_INDENT = 2;
  SCHEMA = 'form-realign/1';
  JOURNAL_EXTENSION = '.form-realign-undo.json';
  NO_LIBRARY = 'none';
  REFUSE_BLOCKED = 'plan-blocked';
  MAX_PIXELS = 32767;
  VALUE_FLAGS = [rfDb, rfProject, rfLibraryDb, rfForm, rfMaxWidth, rfMaxHeight, rfOutput, rfOutputEncoding];
  USAGE_LINE = 'usage: drag-lint form-realign (--project <x.dproj> | --db <file.sqlite>) [--library-db <file.sqlite>] [--form <x.dfm[;y.dfm]>] [--max-client-width <px>] ' +
    '[--max-client-height <px>] [--apply | --undo] [--json | --preview-json | --html] [--output <file>]';

type
  TRealignArgs = record
    Values: array[TFormRealignFlag] of string;
    Given: set of TFormRealignFlag;
    DbPath: string;
    Limits: TRealignLimits;
    function Source: string;
    function Journal: string;
  end;

  { what a run did }
  TRunResult = record
    Plans: TArray<TRealignFormPlan>;
    Gaps: TArray<TFormGap>;
    Backups: TArray<string>;
    Applied: Boolean;
    function Findings: Integer;
    function Repaired: Integer;
  end;

function TRealignArgs.Source: string;
begin
  Result:= if rfProject in Given then ExpandFileName(Values[rfProject]) else DbPath;
end;

function TRealignArgs.Journal: string;
begin
  Result:= DbPath + JOURNAL_EXTENSION;
end;

function TRunResult.Findings: Integer;
begin
  Result:= 0;
  for var Form in Plans do
    Inc(Result, Length(Form.Plan.Items));
end;

function TRunResult.Repaired: Integer;
begin
  Result:= 0;
  for var Form in Plans do
    Inc(Result, Form.Plan.Repaired);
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

function FlagOf(const pTok: string; out pFlag: TFormRealignFlag): Boolean;
begin
  for var Flag:= Low(TFormRealignFlag) to High(TFormRealignFlag) do
    if pTok = FORM_REALIGN_FLAG_NAMES[Flag] then
    begin
      pFlag:= Flag;
      Exit(True);
    end;
  pFlag:= rfHelp;
  Result:= MatchStr(pTok, ['-h', '/?']);
end;

{ False with pError (and pBadFlag for an unknown flag) set. }
function ParseArgs(out pArgs: TRealignArgs; out pError, pBadFlag: string): Boolean;
begin
  pArgs:= Default(TRealignArgs);
  pError:= '';
  pBadFlag:= '';
  var I:= FIRST_ARG;
  while I <= ParamCount do
  begin
    var Tok:= ParamStr(I);
    Inc(I);
    var Flag: TFormRealignFlag;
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

{ '' = the value is a size in pixels, or was not given. }
function ReadLimit(var pArgs: TRealignArgs; pFlag: TFormRealignFlag; pAxis: TRealignAxis): string;
begin
  Result:= '';
  if pFlag not in pArgs.Given then
    Exit;
  var Pixels: Integer;
  if not TryStrToInt(pArgs.Values[pFlag], Pixels) or (Pixels < 1) or (Pixels > MAX_PIXELS) then
    Exit(Format('%s takes a size in pixels, 1 to %d: %s', [FORM_REALIGN_FLAG_NAMES[pFlag], MAX_PIXELS, pArgs.Values[pFlag]]));
  pArgs.Limits.MaxClient[pAxis]:= Pixels;
end;

{ --db, else the index that owns the project. '' = found. }
function DbProblem(var pArgs: TRealignArgs): string;
begin
  Result:= '';
  if rfDb in pArgs.Given then
    pArgs.DbPath:= ExpandFileName(pArgs.Values[rfDb])
  else
  begin
    var Project:= ExpandFileName(pArgs.Values[rfProject]);
    if not TFile.Exists(Project) then
      Exit('project file not found: ' + Project);
    var Manifest: TIndexManifest;
    try
      Manifest:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
    except
      on E: Exception do
        Manifest:= Default(TIndexManifest); { no manifest: the _D-RAG folder of the project }
    end;
    var Claimants: TArray<string>;
    if ResolveOwnProjectDb(Manifest, Project, pArgs.DbPath, Claimants) = pdmAmbiguous then
      Exit(Format('%d indexes hold %s; name one with --db: %s', [Length(Claimants), Project, string.Join('; ', Claimants)]));
  end;
  if not TFile.Exists(pArgs.DbPath) then
    Result:= Format('no index: %s. Build it with `drag-lint index --project <X.dproj>`', [pArgs.DbPath]);
end;

{ '' when the flags fit together. }
function ArgsProblem(var pArgs: TRealignArgs): string;  // dl:ok too-many-exit-points@a183 -- REVIEWED 2026-12-27 INT30: one guard with its own message per pair of options that exclude each other
begin
  if (rfDb in pArgs.Given) = (rfProject in pArgs.Given) then
    Exit('give --project <x.dproj> or --db <file.sqlite>, one of them');
  if [rfApply, rfUndo] <= pArgs.Given then
    Exit('--apply and --undo exclude each other');
  if ([rfJson, rfHtml] <= pArgs.Given) and (rfOutput not in pArgs.Given) then
    Exit('--json and --html together need --output <file>: the page goes to the file and the JSON to the screen');
  if (rfPreviewJson in pArgs.Given) and ([rfJson, rfHtml] * pArgs.Given <> []) then
    Exit('--preview-json goes with neither --json nor --html');
  if ([rfPreviewJson, rfHtml] * pArgs.Given <> []) and ([rfApply, rfUndo] * pArgs.Given <> []) then
    Exit((if rfHtml in pArgs.Given then '--html' else '--preview-json') + ' shows what would be written: it does not go with --apply or --undo');
  if (rfUndo in pArgs.Given) and ([rfForm, rfMaxWidth, rfMaxHeight] * pArgs.Given <> []) then
    Exit('--undo takes back the whole last run: it does not go with --form or a size');
  Result:= ReadLimit(pArgs, rfMaxWidth, raAcross);
  if Result = '' then
    Result:= ReadLimit(pArgs, rfMaxHeight, raDown);
  if Result = '' then
    Result:= DbProblem(pArgs);
end;

{ ---------- the run ---------- }

{ The library index; nil with a warning, because without it the class of a control is often not known. }
function OpenLibrary(const pArgs: TRealignArgs): ISymbolStore;
begin
  Result:= nil;
  if SameText(pArgs.Values[rfLibraryDb], NO_LIBRARY) then
    Exit;
  var Path:= if rfLibraryDb in pArgs.Given then ExpandFileName(pArgs.Values[rfLibraryDb]) else ResolveLibraryDb(Default(TArgs));
  var Why:= '';
  if Path <> '' then
    Result:= OpenLibraryStoreIfCurrent(Path, Why);
  if Result = nil then
    Writeln(ErrOutput, 'drag-lint: warning: no library index for this run, so many control classes are not known and their forms are not changed. ' +
      'Name one with --library-db. ', Why);
end;

function MakePlans(const pArgs: TRealignArgs; const pStore: ISymbolStore; out pGaps: TArray<TFormGap>): TArray<TRealignFormPlan>;
begin
  var Own:= TOwnRoots.Load(if rfProject in pArgs.Given then ExtractFilePath(pArgs.Source) else AnchorDirForDb(pArgs.DbPath));
  if Own.Error <> '' then
    raise ERealignWrite.Create(Own.Error);
  var Ctx:= Default(TV151ProjectCtx);
  Ctx.Store:= pStore;
  Ctx.LibStore:= OpenLibrary(pArgs);
  var Paths:= TList<string>.Create;
  try
    for var FileId in pStore.GetAllFileIds do
    begin
      var Path:= pStore.GetFilePath(FileId);
      if SameText(ExtractFileExt(Path), '.pas') and TFile.Exists(Path) then
        Paths.Add(Path);
    end;
    Ctx.FilePaths:= Paths.ToArray;
  finally
    Paths.Free;
  end;
  Result:= PlanProjectRealign(Ctx, pArgs.Limits, pArgs.Values[rfForm],
    function(pPath: string): Boolean
    begin
      Result:= Own.IsOurs(pPath);
    end, pGaps);
end;

function OnlyPlans(const pForms: TArray<TRealignFormPlan>): TArray<TRealignPlan>;
begin
  Result:= nil;
  for var Form in pForms do
    Result:= Result + [Form.Plan];
end;

{ ---------- the output ---------- }

function MovesText(const pItem: TRealignItem): string;
begin
  var Words: TArray<string>:= nil;
  for var Move in pItem.Moves do
    Words:= Words + [REALIGN_MOVES[Move]];
  Result:= if Words = nil then 'solved by another repair' else string.Join(', ', Words);
end;

procedure AddForm(const pText: TStringBuilder; const pPlan: TRealignPlan);
begin
  pText.AppendLine.AppendLine(pPlan.Path);
  for var Item in pPlan.Items do
  begin
    pText.AppendFormat('  line %d  %s  [%s]  %s', [Item.Line, Item.Key, Item.Rule, Item.Text]).AppendLine;
    if Item.Refusal.Refused then
      pText.Append('      NOT REPAIRED: ').AppendLine(Item.Refusal.Text)
    else
      pText.AppendFormat('      repaired: %s', [MovesText(Item)]).AppendLine;
  end;
  for var Change in pPlan.Changes do
    pText.AppendFormat('    %s.%s: %d -> %d', [if Change.Key = '' then 'form' else Change.Key, Change.Prop, Change.OldValue, Change.NewValue]).AppendLine;
end;

function PlanText(const pArgs: TRealignArgs; const pRun: TRunResult): string;
begin
  var Text:= TStringBuilder.Create;
  try
    Text.AppendFormat('%s: %s', [VERB_NAME, pArgs.Source]).AppendLine;
    Text.AppendFormat('findings: %d in %d form(s), %d can be repaired, %d not', [pRun.Findings, Length(pRun.Plans), pRun.Repaired, pRun.Findings - pRun.Repaired]).AppendLine;
    Text.AppendFormat('counted: %s (only buttons at the border of a window); form-check has more rules, their findings are not repaired here', [string.Join(', ', RealignRules)]).AppendLine;
    for var Gap in pRun.Gaps do
      Text.AppendFormat('%s: %s: %s', [if Gap.Partly then 'not read to its end' else 'could not be read', Gap.Path, Gap.Why]).AppendLine;
    for var Form in pRun.Plans do
      AddForm(Text, Form.Plan);
    Text.AppendLine;
    for var Backup in pRun.Backups do
      Text.Append('backup: ').AppendLine(Backup);
    if pRun.Applied then
      Text.AppendFormat('applied: %d form(s) written. Take it back with --undo.', [Length(pRun.Backups)]).AppendLine
    else
      Text.AppendLine('preview: nothing written (add --apply to write; --html draws each form before and after)');
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

function ItemJson(const pItem: TRealignItem): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('rule', pItem.Rule).AddPair('control', pItem.Key).AddPair('line', TJSONNumber.Create(pItem.Line)).AddPair('text', pItem.Text);
  Result.AddPair('repaired', TJSONBool.Create(not pItem.Refusal.Refused));
  var Moves:= TJSONArray.Create;
  Result.AddPair('moves', Moves);
  for var Move in pItem.Moves do
    Moves.Add(REALIGN_MOVES[Move]);
  Result.AddPair('reason', REALIGN_REASONS[pItem.Refusal.Reason]).AddPair('sentence', pItem.Refusal.Text);
end;

function FormJson(const pPlan: TRealignPlan): TJSONObject;
begin
  Result:= TJSONObject.Create;
  var Items:= TJSONArray.Create;
  var Changes:= TJSONArray.Create;
  Result.AddPair('file', pPlan.Path).AddPair('findings', Items).AddPair('changes', Changes);
  for var Item in pPlan.Items do
    Items.AddElement(ItemJson(Item));
  for var Change in pPlan.Changes do
    Changes.AddElement(TJSONObject.Create.AddPair('control', Change.Key).AddPair('property', Change.Prop).AddPair('line', TJSONNumber.Create(Change.Line))
      .AddPair('old', TJSONNumber.Create(Change.OldValue)).AddPair('new', TJSONNumber.Create(Change.NewValue)));
end;

function PlanJson(const pArgs: TRealignArgs; const pRun: TRunResult): string;
begin
  var Root:= TJSONObject.Create;
  try
    Root.AddPair('schema', SCHEMA).AddPair('source', pArgs.Source).AddPair('applied', TJSONBool.Create(pRun.Applied));
    Root.AddPair('findings', TJSONNumber.Create(pRun.Findings)).AddPair('repaired', TJSONNumber.Create(pRun.Repaired));
    var Rules:= TJSONArray.Create;
    Root.AddPair('rules', Rules);
    for var Rule in RealignRules do
      Rules.Add(Rule);
    var Forms:= TJSONArray.Create;
    var Backups:= TJSONArray.Create;
    Root.AddPair('forms', Forms).AddPair('backups', Backups);
    for var Form in pRun.Plans do
      Forms.AddElement(FormJson(Form.Plan));
    for var Backup in pRun.Backups do
      Backups.Add(Backup);
    AddGapsToJson(Root, pRun.Gaps);
    Result:= JsonDocText(Root, JSON_INDENT) + sLineBreak;
  finally
    Root.Free;
  end;
end;

{ The changed lines of every form, made from the bytes --apply would write. }
function PreviewText(const pArgs: TRealignArgs; const pRun: TRunResult; out pExit: Integer): string;
begin
  var Preview:= TRefactorPreview.Make(VERB_NAME, pArgs.Source, PreviewApplyCmdOfProcess);
  try
    for var Output in RealignOutputs(OnlyPlans(pRun.Plans)) do
      PreviewAddRewrite(Preview, Output.FileName, Output.NewBytes);
  except
    on E: ERealignWrite do
      Preview.Refuse(REFUSE_BLOCKED, E.Message);
  end;
  pExit:= Preview.ExitCode;
  Result:= Preview.ToJson + sLineBreak;
end;

{ Gives back the file. }
function WriteOutput(const pArgs: TRealignArgs; const pText: string): string;
begin
  Result:= ExpandFileName(pArgs.Values[rfOutput]);
  CreateFolderIfMissing(ExtractFilePath(Result));
  TFile.WriteAllBytes(Result, TEncoding.UTF8.GetBytes(pText));
end;

procedure Put(const pArgs: TRealignArgs; const pText, pSummary: string);
begin
  if rfOutput not in pArgs.Given then
  begin
    Write(pText);
    Exit;
  end;
  Writeln(VERB_NAME, ': ', pSummary, ' -> ', WriteOutput(pArgs, pText));
end;

procedure TakeBack(const pArgs: TRealignArgs);
begin
  var Files:= UndoRealign(pArgs.Journal);
  if rfJson in pArgs.Given then
  begin
    var Root:= TJSONObject.Create;
    try
      var Names:= TJSONArray.Create;
      Root.AddPair('schema', SCHEMA).AddPair('undone', Names);
      for var Name in Files do
        Names.Add(Name);
      Put(pArgs, JsonDocText(Root, JSON_INDENT) + sLineBreak, 'taken back');
    finally
      Root.Free;
    end;
    Exit;
  end;
  Put(pArgs, Format('%s: %d form(s) have their old content again%s  %s%s', [VERB_NAME, Length(Files), sLineBreak, string.Join(sLineBreak + '  ', Files), sLineBreak]), 'taken back');
end;

function Execute(const pArgs: TRealignArgs): Integer;
begin
  Result:= EXIT_OK;
  try
    if rfUndo in pArgs.Given then
    begin
      TakeBack(pArgs);
      Exit;
    end;
    var Opened: Boolean;
    var Store:= OpenReadOnlyStore(pArgs.DbPath, Opened);
    if not Opened then
      Exit(EXIT_USAGE);
    var Run:= Default(TRunResult);
    Run.Plans:= MakePlans(pArgs, Store, Run.Gaps);
    if (rfForm in pArgs.Given) and (Run.Plans = nil) and (Run.Gaps = nil) then
      Writeln(ErrOutput, 'note: no form named ', pArgs.Values[rfForm], ' with a finding that can be looked at');
    if rfApply in pArgs.Given then
    begin
      Run.Backups:= ApplyRealign(OnlyPlans(Run.Plans), pArgs.Journal);
      Run.Applied:= Run.Backups <> nil;
    end;
    var Text:= if rfHtml in pArgs.Given then RealignToHtml(pArgs.Source, Run.Plans, Run.Gaps) else if rfPreviewJson in pArgs.Given then PreviewText(pArgs, Run, Result)
      else if rfJson in pArgs.Given then PlanJson(pArgs, Run) else PlanText(pArgs, Run);
    if [rfJson, rfHtml] <= pArgs.Given then
    begin
      WriteOutput(pArgs, Text);
      Write(PlanJson(pArgs, Run));
    end
    else
      Put(pArgs, Text, Format('%d finding(s), %d repaired', [Run.Findings, Run.Repaired]));
  except
    on E: Exception do
      Result:= Fail(E.Message, EXIT_FAIL);
  end;
end;

function RunFormRealignVerb: Integer;
var
  Args: TRealignArgs;
  Error, BadFlag: string;
begin
  if not ParseArgs(Args, Error, BadFlag) then
  begin
    if BadFlag = '' then
      Exit(Fail(Error, EXIT_USAGE));
    WriteCliError(CLI_ERR_UNKNOWN_FLAG, Error, CommandLineWantsJson, 'flag', BadFlag);
    Exit(EXIT_UNKNOWN_FLAG);
  end;
  if rfHelp in Args.Given then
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