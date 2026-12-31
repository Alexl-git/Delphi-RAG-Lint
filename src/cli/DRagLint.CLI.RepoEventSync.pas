unit DRagLint.CLI.RepoEventSync;

{ drag-lint 2.9 -- lane FEV29-C: `repo sync-events`, the field events of one form into the repository and into other forms and
  data modules. The plan is DRagLint.FieldRepo.EventSync, the report of server writes DRagLint.FieldRepo.EventWrites. }

interface

const
  /// <summary>This unit's part of the `repo` sub-verb list in the "use one of" message.</summary>
  /// <remarks>Starts with ', '.</remarks>
  REPO_EVENTSYNC_SUBS = ', sync-events';

/// <summary>True for the sub-verb this unit runs: sync-events.</summary>
/// <param name="pSub">Word behind `repo`.</param>
/// <returns>True when RunRepoEventSyncVerb handles it.</returns>
function IsRepoEventSyncSub(const pSub: string): Boolean;

/// <summary>Runs `repo sync-events --from FORM.dfm [--dataset NAME] [--to A.dfm;B.dfm] [--to-server DM.dfm] [--targets FILE]
/// [--server-project X.dproj] [--project Y.dproj] [--apply | --select FILE]`.</summary>
/// <param name="pPath">The repository file.</param>
/// <param name="pJson">One JSON document instead of text.</param>
/// <returns>0 = done, a dry run included; 1 = no repository, a source form that cannot be read, a plan that changed since the
/// dry run, or a target that could not be written (the others are); 2 = a usage error or a bad --select file.</returns>
/// <remarks>A DRY RUN without --apply or --select. The message of an error is on stderr.</remarks>
function RunRepoEventSyncVerb(const pPath: string; pJson: Boolean): Integer;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  FireDAC.Comp.Client,
  DRagLint.Core.Encoding,
  DRagLint.CLI.RepoDfmWrite,
  DRagLint.CLI.RepoEventSide,
  DRagLint.CLI.TypeFacts,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.ChangeSet,
  DRagLint.FieldRepo.EventSide, // dl:unit DRagLint.FieldRepo.EventSide accepted -- the sides belong to the event sides
  DRagLint.FieldRepo.EventSync,
  DRagLint.FieldRepo.EventWrites;

const
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  SUB_NAME = 'sync-events';
  PLAN_MARK = '# plan ';
  DRY_RUN_LINE = 'dry run: nothing written (add --apply, or --select <file> with the # plan line and the ids, to write)';
  LIST_SEPARATOR = ';';
  WORD_SERVER_PROJECT = 'server-project';
  FLAG_FROM_REPO = '--from-repository';
  FLAG_UNDO = '--undo';

type
  { A command line that cannot be run. }
  EUsage = class(Exception);

  TRunOptions = record
    Sync: TFesOptions;
    ServerProject: string;
    ServerFiles: TArray<string>; // members of the server project
    SelectFile: string;
    Write: Boolean;
  end;

  { What a run has to say. }
  TRunResult = record
    Applied: Integer;
    Log: TArray<string>;
    BdeLines: TArray<string>;
    Notes: TArray<string>;
    Writes: TArray<TFrEventWrite>;
  end;

function IsRepoEventSyncSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_NAME);
end;

function CommandLineFlag(const pFlag: string): Boolean;
begin
  Result := False;
  for var VI := 1 to ParamCount do
    if SameText(ParamStr(VI), pFlag) then
      Exit(True);
end;

function CommandLineValue(const pFlag: string): string;
begin
  Result := '';
  for var VI := 1 to ParamCount - 1 do
    if SameText(ParamStr(VI), pFlag) then
      Exit(ParamStr(VI + 1));
end;

{ ---- the command line ---- }

procedure AddTarget(var pOptions: TRunOptions; const pFile, pSide: string);
var
  VTarget: TFesTarget;
  VOther: TFesTarget;
begin
  VTarget.FileName := TPath.GetFullPath(pFile);
  VTarget.Side := pSide;
  if not TFile.Exists(VTarget.FileName) then
    raise EUsage.Create('the target does not exist: ' + VTarget.FileName);
  if SameText(VTarget.FileName, pOptions.Sync.Source) and (pOptions.Sync.Dataset = '') then
    raise EUsage.Create('the source form is among the targets: ' + VTarget.FileName +
      '. Name the dataset the events are read from (--dataset <name>): the other datasets of the form get them');
  for VOther in pOptions.Sync.Targets do
    if SameText(VOther.FileName, VTarget.FileName) then
      raise EUsage.Create('the target is given twice: ' + VTarget.FileName);
  pOptions.Sync.Targets := pOptions.Sync.Targets + [VTarget];
end;

procedure SetServerProject(var pOptions: TRunOptions; const pProject: string);
begin
  if pProject = '' then
    Exit;
  pOptions.ServerProject := TPath.GetFullPath(pProject);
  if not TFile.Exists(pOptions.ServerProject) then
    raise EUsage.Create('the server project does not exist: ' + pOptions.ServerProject);
  pOptions.ServerFiles := ProjectMemberFiles(pOptions.ServerProject);
end;

{ A form of the server project runs on the server, whether the call says so or not. }
function SideOf(const pOptions: TRunOptions; const pFile: string): string;
begin
  Result := if MatchText(ChangeFileExt(TPath.GetFullPath(pFile), '.pas'), pOptions.ServerFiles) then EVENT_SIDE_SERVER else EVENT_SIDE_CLIENT;
end;

{ Lines `client FILE`, `server FILE`, `server-project FILE`; # starts a comment; paths are relative to the file. }
procedure ReadTargetsFile(var pOptions: TRunOptions; const pFile: string);
var
  VLine, VText, VWord, VPath: string;
  VGap: Integer;
begin
  if pFile = '' then
    Exit;
  if not TFile.Exists(pFile) then
    raise EUsage.Create('the --targets file does not exist: ' + pFile);
  for VLine in TSourceFile.ReadAllLines(pFile) do
  begin
    VText := Trim(VLine);
    if (VText = '') or VText.StartsWith('#') then
      Continue;
    VGap := VText.IndexOfAny([' ', #9]);
    if VGap < 0 then
      raise EUsage.Create('the --targets file has a line without a side (client FILE, server FILE or server-project FILE): ' + VText);
    VWord := VText.Substring(0, VGap);
    VPath := TPath.Combine(ExtractFilePath(TPath.GetFullPath(pFile)), VText.Substring(VGap).Trim);
    if SameText(VWord, WORD_SERVER_PROJECT) then
      SetServerProject(pOptions, VPath)
    else if MatchText(VWord, [EVENT_SIDE_CLIENT, EVENT_SIDE_SERVER]) then
      AddTarget(pOptions, VPath, LowerCase(VWord))
    else
      raise EUsage.Create('the --targets file names no side client, server or server-project: ' + VText);
  end;
end;

function ReadOptions: TRunOptions;
var
  VPart: string;
begin
  Result := Default(TRunOptions);
  if (CommandLineValue('--from') <> '') = CommandLineFlag(FLAG_FROM_REPO) then
    raise EUsage.CreateFmt('give the source form: --from <form.dfm>, or %s for the code the repository holds; one of the two', [FLAG_FROM_REPO]);
  Result.Sync.Source := if CommandLineFlag(FLAG_FROM_REPO) then '' else TPath.GetFullPath(CommandLineValue('--from'));
  if (Result.Sync.Source <> '') and not TFile.Exists(Result.Sync.Source) then
    raise EUsage.Create('the source form does not exist: ' + Result.Sync.Source);
  Result.Sync.Dataset := CommandLineValue('--dataset');
  SetServerProject(Result, CommandLineValue('--server-project'));
  ReadTargetsFile(Result, CommandLineValue('--targets'));
  for VPart in CommandLineValue('--to').Split([LIST_SEPARATOR]) do
    if Trim(VPart) <> '' then
      AddTarget(Result, Trim(VPart), SideOf(Result, Trim(VPart)));
  for VPart in CommandLineValue('--to-server').Split([LIST_SEPARATOR]) do
    if Trim(VPart) <> '' then
      AddTarget(Result, Trim(VPart), EVENT_SIDE_SERVER);
  if Result.Sync.Targets = nil then
    raise EUsage.Create('give a target: --to <a.dfm>[;...] for the client, --to-server <dm.dfm>[;...], or --targets <file>');
  Result.SelectFile := CommandLineValue('--select');
  if (Result.SelectFile <> '') and not TFile.Exists(Result.SelectFile) then
    raise EUsage.Create('the --select file does not exist: ' + Result.SelectFile);
  Result.Write := (CommandLineFlag('--apply') or (Result.SelectFile <> '')) and not CommandLineFlag('--dry-run');
end;

{ ---- the indexes ---- }


{ Report 6: what the server assigns past a client-only event. Reports, never fails a run. }
procedure FindServerWrites(const pPath: string; const pOptions: TRunOptions; pSync: TEventSync; var pResult: TRunResult);
var
  VIndex: string;
  VRepo: TFDConnection;
  VWrite: TFrEventWrite;
begin
  if pOptions.ServerProject = '' then
    Exit;
  VIndex := ProjectIndexFile(pOptions.ServerProject);
  if VIndex = '' then
  begin
    pResult.Notes := pResult.Notes + ['the server code was not checked for assignments past a client event: ' +
      ExtractFileName(pOptions.ServerProject) + ' has no index (drag-lint index --project makes it)'];
    Exit;
  end;
  VRepo := OpenRepository(pPath, True);
  try
    try
      pResult.Writes := ClientOnlyWrites(VRepo, VIndex, pSync.AllEvents);
    except
      on E: Exception do
        pResult.Notes := pResult.Notes + ['the server code was not checked for assignments past a client event: ' + E.Message];
    end;
  finally
    VRepo.Free;
  end;
  for VWrite in pResult.Writes do
    if TFile.Exists(VWrite.FileName) and (TFile.GetLastWriteTime(VWrite.FileName) > TFile.GetLastWriteTime(VIndex)) then
    begin
      pResult.Notes := pResult.Notes + ['the index of ' + ExtractFileName(pOptions.ServerProject) + ' is older than its code: index it again, the lines below may be off'];
      Break;
    end;
end;

{ ---- output ---- }

function MissingText(const pRow: TFesRow): string;
begin
  Result := if pRow.Missing = nil then '' else 'it does not compile there: the target does not declare ' + string.Join(', ', pRow.Missing);
end;

procedure PrintRow(const pRow: TFesRow);
var
  VSet: TFrChangeSet;
  VLine: string;
  VEvent: TFrEventSide;
  VId: Integer;
begin
  VSet.Direction := fdRepoToDfm;
  VSet.Changes := [pRow.Change];
  for VLine in Copy(RenderChangeSetText(VSet), 1) do // without the count line
    Writeln(VLine);
  if pRow.Missing <> nil then
    Writeln('  ', MissingText(pRow));
  for VEvent in pRow.Events do
    Writeln('  ', EventSideLine(VEvent));
  for VId in pRow.Requires do
    Writeln('  needs change ', VId);
end;

procedure PrintText(pSync: TEventSync; const pOptions: TRunOptions; const pRun: TRunResult);
var
  VLine: string;
  VTarget: TFesTarget;
  VRow: TFesRow;
  VWrite: TFrEventWrite;
begin
  Writeln('source ', if pOptions.Sync.Source = '' then 'repository' else ExtractFileName(pOptions.Sync.Source), ': ', EventSideCountsText(CountEventSides(pSync.Events)));
  for VTarget in pOptions.Sync.Targets do
    Writeln('target ', VTarget.Side, ' ', ExtractFileName(VTarget.FileName));
  for VLine in pRun.BdeLines do
    Writeln(VLine);
  Writeln(RenderChangeSetText(pSync.ChangeSet)[0]);
  for VRow in pSync.Rows do
    PrintRow(VRow);
  Writeln(PLAN_MARK, pSync.PlanId);
  for VLine in pSync.Notes + pRun.Notes do
    Writeln('warning: ', VLine);
  for VWrite in pRun.Writes do
    Writeln('rule does not run: ', VWrite.Text);
  for VLine in pRun.Log do
    Writeln(VLine);
  Writeln(if pOptions.Write then 'applied: ' + IntToStr(pRun.Applied) + ' changes' else DRY_RUN_LINE);
end;

function StringsJson(const pLines: TArray<string>): TJSONArray;
var
  VLine: string;
begin
  Result := TJSONArray.Create;
  for VLine in pLines do
    Result.Add(VLine);
end;

{ Per row what the change set does not say. }
function RowsJson(pSync: TEventSync; const pOptions: TRunOptions): TJSONArray;
var
  VRow: TFesRow;
  VItem: TJSONObject;
  VNeeds: TJSONArray;
  VId: Integer;
begin
  Result := TJSONArray.Create;
  for VRow in pSync.Rows do
  begin
    VItem := TJSONObject.Create;
    Result.AddElement(VItem);
    VItem.AddPair('id', TJSONNumber.Create(VRow.Change.Id));
    VItem.AddPair('file', if VRow.Target < 0 then '' else pOptions.Sync.Targets[VRow.Target].FileName);
    VItem.AddPair('events', EventSidesJson(VRow.Events));
    VItem.AddPair('missing', StringsJson(VRow.Missing));
    VItem.AddPair('note', MissingText(VRow));
    VNeeds := TJSONArray.Create;
    VItem.AddPair('needs', VNeeds);
    for VId in VRow.Requires do
      VNeeds.Add(VId);
  end;
end;

function TargetsJson(const pOptions: TRunOptions): TJSONArray;
var
  VTarget: TFesTarget;
  VItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for VTarget in pOptions.Sync.Targets do
  begin
    VItem := TJSONObject.Create;
    Result.AddElement(VItem);
    VItem.AddPair('file', VTarget.FileName);
    VItem.AddPair('side', VTarget.Side);
  end;
end;

function WritesJson(const pWrites: TArray<TFrEventWrite>): TJSONArray;
var
  VWrite: TFrEventWrite;
  VItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for VWrite in pWrites do
  begin
    VItem := TJSONObject.Create;
    Result.AddElement(VItem);
    VItem.AddPair('file', VWrite.FileName);
    VItem.AddPair('line', TJSONNumber.Create(VWrite.Line));
    VItem.AddPair('code', VWrite.Code);
    VItem.AddPair('event', VWrite.Owner + '.' + VWrite.Item + '.' + VWrite.Event);
    VItem.AddPair('tableKnown', TJSONBool.Create(VWrite.TableKnown));
  end;
end;

procedure PrintJson(pSync: TEventSync; const pOptions: TRunOptions; const pRun: TRunResult);
var
  VRoot: TJSONObject;
begin
  VRoot := TJSONObject.Create;
  try
    VRoot.AddPair('verb', SUB_NAME);
    VRoot.AddPair('source', pOptions.Sync.Source);
    VRoot.AddPair('targets', TargetsJson(pOptions));
    VRoot.AddPair('events', EventSidesJson(pSync.Events));
    VRoot.AddPair('bde', StringsJson(pRun.BdeLines));
    VRoot.AddPair('changeSet', TJSONObject.ParseJSONValue(RenderChangeSetJson(pSync.ChangeSet)));
    VRoot.AddPair('rows', RowsJson(pSync, pOptions));
    VRoot.AddPair('plan', pSync.PlanId);
    VRoot.AddPair('warnings', StringsJson(pSync.Notes + pRun.Notes));
    VRoot.AddPair('serverWrites', WritesJson(pRun.Writes));
    VRoot.AddPair('applied', TJSONNumber.Create(pRun.Applied));
    VRoot.AddPair('log', StringsJson(pRun.Log));
    VRoot.AddPair('errors', StringsJson(pSync.Errors));
    Writeln(VRoot.ToJSON);
  finally
    VRoot.Free;
  end;
end;

{ ---- the run ---- }

function Run(const pPath: string; var pOptions: TRunOptions; pJson: Boolean): Integer;
var
  VSync: TEventSync;
  VRun: TRunResult;
  VFiles: TArray<string>;
  VTarget: TFesTarget;
  VChosen: TArray<TFrChange>;
  VIndex: TFDConnection;
  VError, VNote: string;
begin
  VRun := Default(TRunResult);
  VFiles := nil;
  for VTarget in pOptions.Sync.Targets do
    VFiles := VFiles + [VTarget.FileName];
  pOptions.Sync.Bde := DfmWriteBdeRules(VFiles, pPath, VRun.BdeLines);
  VIndex := OpenProjectIndex(CommandLineValue('--project'), VNote);
  if VNote <> '' then
    VRun.Notes := [VNote];
  VSync := nil;
  try
    pOptions.Sync.Index := VIndex;
    VSync := TEventSync.Create(pPath, pOptions.Sync);
    if pOptions.Write then
    begin
      VChosen := ChosenPlanChanges(VSync.ChangeSet, VSync.PlanId, pOptions.SelectFile);
      VRun.Log := VSync.Apply(VChosen);
      VRun.Applied := VSync.AppliedCount;
    end;
    FindServerWrites(pPath, pOptions, VSync, VRun);
    if pJson then
      PrintJson(VSync, pOptions, VRun)
    else
      PrintText(VSync, pOptions, VRun);
    for VError in VSync.Errors do
      Writeln(ErrOutput, 'repo ', SUB_NAME, ': ', VError);
    Result := if VSync.Errors = nil then EXIT_OK else EXIT_FAIL;
  finally
    VSync.Free;
    VIndex.Free;
  end;
end;

{ Takes the last sync into each named form back. }
procedure RunUndo(pJson: Boolean);
var
  VPart, VLine: string;
  VFiles: TArray<string>;
  VRoot: TJSONObject;
begin
  if CommandLineFlag('--apply') or CommandLineFlag('--select') or CommandLineFlag('--from') or CommandLineFlag(FLAG_FROM_REPO) then
    raise EUsage.CreateFmt('%s goes with --to or --to-server only', [FLAG_UNDO]);
  VFiles := nil;
  for VPart in (CommandLineValue('--to') + LIST_SEPARATOR + CommandLineValue('--to-server')).Split([LIST_SEPARATOR]) do
    if Trim(VPart) <> '' then
      if not CommandLineFlag('--dry-run') then
        VFiles := VFiles + UndoEventSync(TPath.GetFullPath(Trim(VPart)))
      else if TFile.Exists(EventSyncJournal(TPath.GetFullPath(Trim(VPart)))) then
        VFiles := VFiles + [EventSyncJournal(TPath.GetFullPath(Trim(VPart)))]
      else
        raise EFesError.Create('there is no run to take back: ' + EventSyncJournal(TPath.GetFullPath(Trim(VPart))) + ' does not exist');
  if VFiles = nil then
    raise EUsage.CreateFmt('give the form to take back: %s --to <form.dfm>', [FLAG_UNDO]);
  if pJson then
  begin
    VRoot := TJSONObject.Create;
    try
      VRoot.AddPair('verb', SUB_NAME);
      VRoot.AddPair(if CommandLineFlag('--dry-run') then 'journals' else 'undone', StringsJson(VFiles));
      Writeln(VRoot.ToJSON);
    finally
      VRoot.Free;
    end;
    Exit;
  end;
  for VLine in VFiles do
    Writeln(if CommandLineFlag('--dry-run') then 'dry run, nothing written: it would use ' else 'restored: ', VLine);
end;

function RunRepoEventSyncVerb(const pPath: string; pJson: Boolean): Integer;
var
  VOptions: TRunOptions;
begin
  try
    if CommandLineFlag(FLAG_UNDO) then
    begin
      RunUndo(pJson);
      Exit(EXIT_OK);
    end;
    VOptions := ReadOptions;
    if not TFile.Exists(pPath) then
      raise ERepoError.Create('the repository does not exist (run repo init first): ' + pPath);
    Result := Run(pPath, VOptions, pJson);
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, 'repo ', SUB_NAME, ': ', E.Message);
      Result := if (E is EUsage) or (E is EFrChangeSetError) or (E is EFesError) then EXIT_USAGE else EXIT_FAIL;
    end;
  end;
end;

end.