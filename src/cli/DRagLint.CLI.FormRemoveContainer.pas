unit DRagLint.CLI.FormRemoveContainer;

{ drag-lint 2.14: the `form-remove-container` verb. Reads its flags, asks DRagLint.Refactor.RemoveContainer for the plans, prints them, and writes the
  form file and its unit only with --apply. Parses its own flags; the accepted ones are in ONE table named FORM_REMOVE_CONTAINER_FLAG_NAMES, which the
  docs-sync guard reads. }

interface

type
  /// <summary>The flags `form-remove-container` accepts.</summary>
  TFormRemoveContainerFlag = (cfDb, cfProject, cfLibraryDb, cfForm, cfName, cfApply, cfUndo, cfNoCompileGate, cfPlatform, cfRsVars, cfBuildTimeout, cfJson, cfPreviewJson,
    cfHelp, cfOutputEncoding);

const
  /// <summary>The spelling of each flag; the docs-sync guard reads this table as the accepted-flag set of the verb.</summary>
  FORM_REMOVE_CONTAINER_FLAG_NAMES: array[TFormRemoveContainerFlag] of string = ('--db', '--project', '--library-db', '--form', '--name', '--apply', '--undo',
    '--no-compile-gate', '--platform', '--rsvars', '--build-timeout', '--json', '--preview-json', '--help', '--output-encoding');

/// <summary>Runs the `form-remove-container` verb from the process command line (ParamStr(2) onwards).</summary>
/// <returns>0 = the plan or the list was printed, or the run was applied or taken back; 1 = nothing was written because a file is held or changed, or the
/// project does not build; 2 = usage error, no index, or the container is refused; 3 = unknown flag.</returns>
function RunFormRemoveContainerVerb: Integer;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  Winapi.Windows, { INFINITE }
  DRagLint.CLI.FormProject,
  DRagLint.CLI.HelpText,
  DRagLint.CLI.LooseFix, { NotCompiledLine }
  DRagLint.Core.CliError, // dl:unit DRagLint.Core.CliError accepted -- the unknown-flag text every verb uses
  DRagLint.Core.JsonFile,
  DRagLint.FieldRepo.DfmWrite,
  DRagLint.Refactor.CompileGate,  // dl:unit DRagLint.Refactor.CompileGate accepted -- the settings of the build travel with the verbs that write through it
  DRagLint.Refactor.Preview,
  DRagLint.Refactor.RemoveContainer,
  DRagLint.Refactor.RemoveContainerWrite,
  DRagLint.Report.FormSource;

const
  VERB_NAME = 'form-remove-container';
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  EXIT_UNKNOWN_FLAG = 3;
  FIRST_ARG = 2; { ParamStr(1) is the verb }
  JSON_INDENT = 2;
  SCHEMA = 'form-remove-container/1';
  JOURNAL_EXTENSION = '.form-remove-container-undo.json';
  REFUSED = 'container-refused';
  VALUE_FLAGS = [cfDb, cfProject, cfLibraryDb, cfForm, cfName, cfPlatform, cfRsVars, cfBuildTimeout, cfOutputEncoding];
  BUILD_FLAGS = [cfPlatform, cfRsVars, cfBuildTimeout];
  USAGE_LINE = 'usage: drag-lint form-remove-container (--project <x.dproj> | --db <file.sqlite>) [--library-db <file.sqlite>] [--form <x.dfm>] [--name <Panel>] ' +
    '[--apply [--no-compile-gate] [--platform <p>] [--rsvars <bat>] [--build-timeout <s>] | --undo] [--json | --preview-json]';

type
  TContainerArgs = record
    Values: array[TFormRemoveContainerFlag] of string;
    Given: set of TFormRemoveContainerFlag;
    Home: TFormProject;
    function Journal: string;
  end;

  { what a run did }
  TRunResult = record
    Plans: TArray<TContainerPlan>;
    Gaps: TArray<TFormGap>;
    Backups: TArray<string>;
    function GoCount: Integer;
  end;

function TContainerArgs.Journal: string;
begin
  Result:= Home.DbPath + JOURNAL_EXTENSION;
end;

function TRunResult.GoCount: Integer;
begin
  Result:= 0;
  for var Plan in Plans do
    Inc(Result, Ord(Plan.CanGo));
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

function FlagOf(const pTok: string; out pFlag: TFormRemoveContainerFlag): Boolean;
begin
  for var Flag:= Low(TFormRemoveContainerFlag) to High(TFormRemoveContainerFlag) do
    if pTok = FORM_REMOVE_CONTAINER_FLAG_NAMES[Flag] then
    begin
      pFlag:= Flag;
      Exit(True);
    end;
  pFlag:= cfHelp;
  Result:= MatchStr(pTok, ['-h', '/?']);
end;

{ False with pError (and pBadFlag for an unknown flag) set. }
function ParseArgs(out pArgs: TContainerArgs; out pError, pBadFlag: string): Boolean;
begin
  pArgs:= Default(TContainerArgs);
  pError:= '';
  pBadFlag:= '';
  var I:= FIRST_ARG;
  while I <= ParamCount do
  begin
    var Tok:= ParamStr(I);
    Inc(I);
    var Flag: TFormRemoveContainerFlag;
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

{ '' when the flags fit together. }
function ArgsProblem(var pArgs: TContainerArgs): string;  // dl:ok too-many-exit-points@28e8 -- REVIEWED 2026-12-29 ORMCONT314: guard clauses, one per pair of flags that does not fit
begin
  if [cfApply, cfUndo] <= pArgs.Given then
    Exit('--apply and --undo exclude each other');
  if [cfJson, cfPreviewJson] <= pArgs.Given then
    Exit('--json and --preview-json exclude each other');
  if (cfPreviewJson in pArgs.Given) and ([cfApply, cfUndo] * pArgs.Given <> []) then
    Exit('--preview-json shows what would be written: it does not go with --apply or --undo');
  if (cfUndo in pArgs.Given) and ([cfForm, cfName] * pArgs.Given <> []) then
    Exit('--undo takes back the last run: it does not go with --form or --name');
  if ([cfApply, cfPreviewJson] * pArgs.Given <> []) and not ([cfForm, cfName] <= pArgs.Given) then
    Exit('--apply and --preview-json are for one container: name it with --form and --name');
  if (cfNoCompileGate in pArgs.Given) and (BUILD_FLAGS * pArgs.Given <> []) then
    Exit('--no-compile-gate builds nothing, so it does not go with --platform, --rsvars or --build-timeout');
  if (cfApply not in pArgs.Given) and ((BUILD_FLAGS + [cfNoCompileGate]) * pArgs.Given <> []) then
    Exit('--no-compile-gate, --platform, --rsvars and --build-timeout go with --apply only');
  if (cfApply in pArgs.Given) and (cfProject not in pArgs.Given) and (cfNoCompileGate not in pArgs.Given) then
    Exit('--apply builds the project before and after: name it with --project, or write without a build with --no-compile-gate');
  if (cfBuildTimeout in pArgs.Given) and (StrToIntDef(pArgs.Values[cfBuildTimeout], -1) < 0) then
    Exit('--build-timeout takes seconds, 0 = no limit: ' + pArgs.Values[cfBuildTimeout]);
  pArgs.Home.Db:= pArgs.Values[cfDb];
  pArgs.Home.Project:= pArgs.Values[cfProject];
  pArgs.Home.LibraryDb:= pArgs.Values[cfLibraryDb];
  pArgs.Home.KnowsStandard:= True;
  Result:= pArgs.Home.Locate;
end;

{ ---------- the output ---------- }

function ChangeText(const pChange: TContainerChange): string;
begin
  Result:= Format('%s.%s: %s', [pChange.Control, pChange.Prop, if pChange.NewValue = '' then pChange.OldValue + ' goes, the default stays'
    else if pChange.OldValue = '' then 'new, ' + pChange.NewValue else pChange.OldValue + ' -> ' + pChange.NewValue]);
end;

procedure AddPlan(const pText: TStringBuilder; const pPlan: TContainerPlan);
begin
  pText.AppendLine.AppendFormat('%s:%d  %s: %s in %s, %d control(s) inside  %s', [pPlan.FormPath, pPlan.Line, pPlan.Name, pPlan.ClsName, if pPlan.ParentName = '' then 'the form' else pPlan.ParentName,
    Length(pPlan.Children), if pPlan.CanGo then 'CAN GO' else 'REFUSED']).AppendLine;
  for var Obstacle in pPlan.Obstacles do
    pText.AppendFormat('    %s:%d  %s', [Obstacle.Path, Obstacle.Line, Obstacle.Text]).AppendLine;
  for var Change in pPlan.Changes do
    pText.AppendFormat('    line %d  %s', [Change.Line, ChangeText(Change)]).AppendLine;
  for var Note in pPlan.Notes do
    pText.Append('    note: ').AppendLine(Note);
end;

function PlanText(const pArgs: TContainerArgs; const pRun: TRunResult): string;
begin
  var Text:= TStringBuilder.Create;
  try
    Text.AppendFormat('%s: %s', [VERB_NAME, pArgs.Home.Source]).AppendLine;
    Text.AppendFormat('containers: %d, %d can go, %d refused', [Length(pRun.Plans), pRun.GoCount, Length(pRun.Plans) - pRun.GoCount]).AppendLine;
    for var Gap in pRun.Gaps do
      Text.AppendFormat('%s: %s: %s', [if Gap.Partly then 'not read to its end' else 'could not be read', Gap.Path, Gap.Why]).AppendLine;
    for var Plan in pRun.Plans do
      AddPlan(Text, Plan);
    Text.AppendLine;
    for var Backup in pRun.Backups do
      Text.Append('backup: ').AppendLine(Backup);
    if pRun.Backups <> nil then
      Text.AppendLine('applied: the form file and its unit are written. Take it back with --undo.')
    else if cfApply in pArgs.Given then
      Text.AppendLine('nothing written: the container stays, see the reasons above')
    else
      Text.AppendLine('preview: nothing written (--form <x.dfm> --name <Panel> --apply takes one container away)');
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

function PlanToJson(const pPlan: TContainerPlan): TJSONObject;
begin
  Result:= TJSONObject.Create;
  var Children:= TJSONArray.Create;
  var Reasons:= TJSONArray.Create;
  var Changes:= TJSONArray.Create;
  var Notes:= TJSONArray.Create;
  Result.AddPair('form', pPlan.FormPath).AddPair('unit', pPlan.UnitPath).AddPair('name', pPlan.Name).AddPair('class', pPlan.ClsName).AddPair('parent', pPlan.ParentName);
  Result.AddPair('line', TJSONNumber.Create(pPlan.Line)).AddPair('can_go', TJSONBool.Create(pPlan.CanGo)).AddPair('children', Children);
  Result.AddPair('reasons', Reasons).AddPair('changes', Changes).AddPair('notes', Notes);
  for var Child in pPlan.Children do
    Children.Add(Child);
  for var Obstacle in pPlan.Obstacles do
    Reasons.AddElement(TJSONObject.Create.AddPair('file', Obstacle.Path).AddPair('line', TJSONNumber.Create(Obstacle.Line)).AddPair('text', Obstacle.Text));
  for var Change in pPlan.Changes do
    Changes.AddElement(TJSONObject.Create.AddPair('control', Change.Control).AddPair('property', Change.Prop).AddPair('line', TJSONNumber.Create(Change.Line))
      .AddPair('old', Change.OldValue).AddPair('new', Change.NewValue));
  for var Note in pPlan.Notes do
    Notes.Add(Note);
end;

function PlanJson(const pArgs: TContainerArgs; const pRun: TRunResult): string;
begin
  var Root:= TJSONObject.Create;
  try
    var Containers:= TJSONArray.Create;
    var Backups:= TJSONArray.Create;
    Root.AddPair('schema', SCHEMA).AddPair('source', pArgs.Home.Source).AddPair('applied', TJSONBool.Create(pRun.Backups <> nil));
    Root.AddPair('can_go', TJSONNumber.Create(pRun.GoCount)).AddPair('refused', TJSONNumber.Create(Length(pRun.Plans) - pRun.GoCount));
    Root.AddPair('containers', Containers).AddPair('backups', Backups);
    for var Plan in pRun.Plans do
      Containers.AddElement(PlanToJson(Plan));
    for var Backup in pRun.Backups do
      Backups.Add(Backup);
    AddGapsToJson(Root, pRun.Gaps);
    Result:= JsonDocText(Root, JSON_INDENT) + sLineBreak;
  finally
    Root.Free;
  end;
end;

{ The changed lines of both files, made from the bytes --apply would write. }
function PreviewText(const pPlan: TContainerPlan; out pExit: Integer): string;
begin
  var Preview:= TRefactorPreview.Make(VERB_NAME, pPlan.FormClass + '.' + pPlan.Name, PreviewApplyCmdOfProcess);
  if not pPlan.CanGo then
    Preview.Refuse(REFUSED, Format('%s:%d: %s', [pPlan.Obstacles[0].Path, pPlan.Obstacles[0].Line, pPlan.Obstacles[0].Text]))
  else
    try
      for var Output in ContainerOutputs(pPlan) do
        PreviewAddRewrite(Preview, Output.FileName, Output.NewBytes);
    except
      on E: EContainerWrite do
        Preview.Refuse(REFUSED, E.Message);
    end;
  pExit:= Preview.ExitCode;
  Result:= Preview.ToJson + sLineBreak;
end;

{ ---------- the run ---------- }

procedure TakeBack(const pArgs: TContainerArgs);
begin
  var Files:= UndoContainer(pArgs.Journal);
  if cfJson not in pArgs.Given then
  begin
    Writeln(VERB_NAME, ': ', Length(Files), ' file(s) have their old content again');
    for var Name in Files do
      Writeln('  ', Name);
    Exit;
  end;
  var Root:= TJSONObject.Create;
  try
    var Names:= TJSONArray.Create;
    Root.AddPair('schema', SCHEMA).AddPair('undone', Names);
    for var Name in Files do
      Names.Add(Name);
    Writeln(JsonDocText(Root, JSON_INDENT));
  finally
    Root.Free;
  end;
end;

{ Through the compile gate; nil = it refused, and the reason is on stderr. }
function WriteAndBuild(const pArgs: TContainerArgs; const pPlan: TContainerPlan; const pOutputs: TArray<TDfmwOutput>): TArray<string>;
begin
  var Request:= Default(TGateRequest);
  Request.Project:= pArgs.Home.Source;
  Request.Platform:= pArgs.Values[cfPlatform];
  Request.Verb:= VERB_NAME;
  Request.Header:= Format('[%s] %s --apply: %s of %s', [FormatDateTime('yyyy-mm-dd hh:nn:ss', Now), VERB_NAME, pPlan.Name, pPlan.FormClass]);
  Request.LogDir:= FreshScratchName('_build');
  if pArgs.Values[cfRsVars] <> '' then
    Request.RsVars:= ExpandFileName(pArgs.Values[cfRsVars]);
  var Seconds:= StrToIntDef(pArgs.Values[cfBuildTimeout], 0);
  GBuildTimeoutMs:= if Seconds <= 0 then INFINITE else Cardinal(Seconds) * MSecsPerSec;
  var Gate: TGateOutcome;
  OpenGateStandDown(VERB_NAME, pArgs.Home.DbPath);
  try
    Result:= WriteContainerGated(pOutputs, Request, pArgs.Journal, Gate);
  finally
    CloseGateStandDown;
  end;
  for var Line in GateMessageReport(Gate) do
    Writeln(ErrOutput, Line);
  if Result = nil then
    Writeln(ErrOutput, 'REFUSED (', Gate.Refusal, '): ', VERB_NAME, ': ', Gate.Detail);
end;

function Execute(var pArgs: TContainerArgs): Integer;  // dl:ok too-many-exit-points@f886 -- REVIEWED 2026-12-29 ORMCONT314: each way out has its exit code, before anything is written
begin
  Result:= EXIT_OK;
  try
    if cfUndo in pArgs.Given then
    begin
      TakeBack(pArgs);
      Exit;
    end;
    if not pArgs.Home.Open then
      Exit(EXIT_USAGE);
    var Run:= Default(TRunResult);
    Run.Plans:= PlanContainers(pArgs.Home.Ctx, pArgs.Values[cfForm], pArgs.Values[cfName], pArgs.Home.OwnFiles(), Run.Gaps);
    pArgs.Home.Ctx.Store:= nil; { closed before the compile gate builds }
    pArgs.Home.Ctx.LibStore:= nil;
    if (cfName in pArgs.Given) and (Run.Plans = nil) then
      Exit(Fail(Format('there is no component %s in %s', [pArgs.Values[cfName], if cfForm in pArgs.Given then pArgs.Values[cfForm] else 'the forms of the project']), EXIT_FAIL));
    if ([cfApply, cfPreviewJson] * pArgs.Given <> []) and (Length(Run.Plans) <> 1) then
      Exit(Fail(Format('%d forms or objects have this name; give --form with its path', [Length(Run.Plans)]), EXIT_USAGE));
    if cfPreviewJson in pArgs.Given then
    begin
      Write(PreviewText(Run.Plans[0], Result));
      Exit;
    end;
    if (cfApply in pArgs.Given) and Run.Plans[0].CanGo then
    begin
      var Outputs:= ContainerOutputs(Run.Plans[0]);
      if cfNoCompileGate in pArgs.Given then
      begin
        Run.Backups:= WriteContainer(Outputs, pArgs.Journal);
        Writeln(ErrOutput, NotCompiledLine(Run.Backups));
      end
      else
        Run.Backups:= WriteAndBuild(pArgs, Run.Plans[0], Outputs);
      if Run.Backups = nil then
        Exit(EXIT_FAIL);
    end;
    Write(if cfJson in pArgs.Given then PlanJson(pArgs, Run) else PlanText(pArgs, Run));
    if (cfName in pArgs.Given) and (Run.GoCount < Length(Run.Plans)) then
      Result:= EXIT_USAGE;
  except
    on E: Exception do
      Result:= Fail(E.Message, EXIT_FAIL);
  end;
end;

function RunFormRemoveContainerVerb: Integer;
var
  Args: TContainerArgs;
  Error, BadFlag: string;
begin
  if not ParseArgs(Args, Error, BadFlag) then
  begin
    if BadFlag = '' then
      Exit(Fail(Error, EXIT_USAGE));
    WriteUnknownOption(BadFlag);
    Exit(EXIT_UNKNOWN_FLAG);
  end;
  if cfHelp in Args.Given then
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
