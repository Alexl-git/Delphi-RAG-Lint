unit DRagLint.CLI.RepoEventSide;

{ drag-lint 2.9 -- lane FEV29-A: `repo event-side`, which side (client, server, both) runs each stored field event. The rule
  and the rows are DRagLint.FieldRepo.EventSide. }

interface

uses
  System.JSON,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.EventSide;

const
  /// <summary>This unit's part of the `repo` sub-verb list in the "use one of" message.</summary>
  /// <remarks>Starts with ', '.</remarks>
  REPO_EVENTSIDE_SUBS = ', event-side';

/// <summary>True for the sub-verb this unit runs: event-side.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True when RunRepoEventSideVerb handles it.</returns>
function IsRepoEventSideSub(const pSub: string): Boolean;

/// <summary>Runs `repo event-side --list | --set TABLE.FIELD.Event=SIDE ... | --derive [--apply]`.</summary>
/// <param name="pPath">The repository file (already resolved from --repo / --project).</param>
/// <param name="pJson">--json: --list prints one JSON document.</param>
/// <returns>0 = done; 1 = no repository, a repository below schema 13 for --set and --derive --apply (the message names
/// `repo migrate --apply`), no list of user interface names, or a read or write error; 2 = usage error, an unknown side or
/// an event with no stored code. The message is on stderr.</returns>
/// <remarks>--list and --derive without --apply open the file read-only. Several --set are written all or none.
/// Reads ParamStr; not thread-safe.</remarks>
function RunRepoEventSideVerb(const pPath: string; pJson: Boolean): Integer;

/// <summary>Adds the counts per side to the document of `repo info --json`.</summary>
/// <param name="pRoot">The document; it owns the new object eventSides.</param>
/// <param name="pRepo">The open repository.</param>
procedure AddEventSideInfo(pRoot: TJSONObject; pRepo: TFDConnection);

/// <summary>An event with its side as the list shows it.</summary>
/// <param name="pEvent">The event.</param>
/// <returns>`TABLE.FIELD.Event = side (source: reason); warning: ...`.</returns>
function EventSideLine(const pEvent: TFrEventSide): string;

/// <summary>The index of a project, beside it.</summary>
/// <param name="pProject">The .dproj file.</param>
/// <returns>'' when there is none.</returns>
function ProjectIndexFile(const pProject: string): string;

/// <summary>Opens the index of a project read-only.</summary>
/// <param name="pProject">The .dproj file; '' = none.</param>
/// <param name="pNote">Receives what a project without an index means for the warnings; '' else.</param>
/// <returns>nil without a project or an index; owned by the caller.</returns>
/// <remarks>No index is no error: --project may only name the repository.</remarks>
function OpenProjectIndex(const pProject: string; out pNote: string): TFDConnection;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Core.Model, // dl:unit DRagLint.Core.Model accepted -- DRAG_HOME_DIR names the folder the project indexes live in
  DRagLint.Storage.FileMembership,
  DRagLint.FieldRepo.EventUiUse,
  DRagLint.FieldRepo.Schema; // dl:unit DRagLint.FieldRepo.Schema accepted -- opens the repository of that schema

const
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  SUB_NAME = 'event-side';
  INDEX_BUSY_MS = 5000;

function IsRepoEventSideSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_NAME);
end;

function CommandLineValues(const pFlag: string): TArray<string>;
var
  VI: Integer;
begin
  Result := nil;
  for VI := 1 to ParamCount - 1 do
    if SameText(ParamStr(VI), pFlag) then
      Result := Result + [ParamStr(VI + 1)];
end;

function CommandLineFlag(const pFlag: string): Boolean;
var
  VI: Integer;
begin
  Result := False;
  for VI := 1 to ParamCount do
    if SameText(ParamStr(VI), pFlag) then
      Exit(True);
end;

function ProjectIndexFile(const pProject: string): string;
begin
  Result := TPath.Combine(TPath.Combine(ExtractFilePath(TPath.GetFullPath(pProject)), DRAG_HOME_DIR), TPath.GetFileNameWithoutExtension(pProject) + '.sqlite');
  if not TFile.Exists(Result) then
    Result := '';
end;

function OpenProjectIndex(const pProject: string; out pNote: string): TFDConnection;
var
  VFile: string;
begin
  pNote := '';
  if pProject = '' then
    Exit(nil);
  VFile := ProjectIndexFile(pProject);
  if VFile = '' then
  begin
    pNote := ExtractFileName(pProject) + ' has no index (drag-lint index --project makes it): a dialog in a routine of another unit is not found';
    Exit(nil);
  end;
  Result := TFDConnection.Create(nil);
  try
    ConnectReadOnly(Result, VFile, INDEX_BUSY_MS);
  except
    Result.Free;
    raise;
  end;
end;

{ The warnings only a form can give: its components, and routines of its unit (with an index, of other units too). }
procedure AddWarningsOfForm(var pEvents: TArray<TFrEventSide>; const pDfm, pProject: string);
var
  VForm: TFrFormCode;
  VIndex: TFDConnection;
  VNote: string;
begin
  VIndex := OpenProjectIndex(pProject, VNote);
  if VNote <> '' then
    Writeln(ErrOutput, 'warning: ', VNote);
  VForm := nil;
  try
    VForm := TFrFormCode.Create(pDfm, VIndex);
    AddFormWarnings(pEvents, VForm);
  finally
    VForm.Free;
    VIndex.Free;
  end;
end;

{ The first value of a flag; '' = not given. }
function FirstValue(const pFlag: string): string;
var
  VValues: TArray<string>;
begin
  VValues := CommandLineValues(pFlag);
  Result := if VValues = nil then '' else VValues[0];
end;

function EventSideLine(const pEvent: TFrEventSide): string;
begin
  Result := pEvent.Path;
  if not SameText(pEvent.Scope, REPO_LAYOUT_FIELD) and not pEvent.IsOfDataset then
    Result := Result + ' [' + pEvent.Scope + ']';
  Result := Result + ' = ' + pEvent.Side + ' (' + pEvent.Source +
    (if pEvent.Reason = '' then '' else ': ' + pEvent.Reason) + ')' +
    (if pEvent.Warning = '' then '' else '; warning: ' + pEvent.Warning) +
    (if pEvent.Fields = '' then '' else '; fields: ' + pEvent.Fields) +
    (if pEvent.Note = '' then '' else '; no single table: ' + pEvent.Note);
end;

function CountsJson(const pCounts: TFrEventSideCounts): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('client', TJSONNumber.Create(pCounts.Client));
  Result.AddPair('server', TJSONNumber.Create(pCounts.Server));
  Result.AddPair('both', TJSONNumber.Create(pCounts.Both));
  Result.AddPair('warnings', TJSONNumber.Create(pCounts.Warnings));
  Result.AddPair('set', TJSONNumber.Create(pCounts.ByHand));
end;

procedure AddEventSideInfo(pRoot: TJSONObject; pRepo: TFDConnection);
begin
  pRoot.AddPair('eventSides', CountsJson(CountEventSides(LoadEventSides(pRepo))));
end;

procedure ListSides(pRepo: TFDConnection; const pPath, pTable: string; pJson: Boolean);
var
  VEvents: TArray<TFrEventSide>;
  VEvent: TFrEventSide;
  VRoot: TJSONObject;
begin
  VEvents := LoadEventSides(pRepo, pTable);
  if FirstValue('--dfm') <> '' then
    AddWarningsOfForm(VEvents, FirstValue('--dfm'), FirstValue('--project'));
  if not pJson then
  begin
    for VEvent in VEvents do
      Writeln(EventSideLine(VEvent));
    Writeln(EventSideCountsText(CountEventSides(VEvents)));
    Exit;
  end;
  VRoot := TJSONObject.Create;
  try
    VRoot.AddPair('verb', SUB_NAME);
    VRoot.AddPair('repo', pPath);
    VRoot.AddPair('schema', TJSONNumber.Create(RepoSchemaVersion(pRepo)));
    VRoot.AddPair('events', EventSidesJson(VEvents));
    VRoot.AddPair('counts', CountsJson(CountEventSides(VEvents)));
    Writeln(VRoot.ToJSON);
  finally
    VRoot.Free;
  end;
end;

procedure SetSides(pRepo: TFDConnection; const pAssignments: TArray<string>);
var
  VAssignment, VLine: string;
  VEvent: TFrEventSide;
  VLines: TArray<string>;
begin
  VLines := nil;
  pRepo.StartTransaction;
  try
    for VAssignment in pAssignments do
      for VEvent in SetEventSide(pRepo, VAssignment) do
        VLines := VLines + [EventSideLine(VEvent)];
    pRepo.Commit;
  except
    pRepo.Rollback;
    raise;
  end;
  for VLine in VLines do
    Writeln(VLine);
end;

procedure DeriveSides(pRepo: TFDConnection; const pTable: string; pApply: Boolean);
var
  VChanges: TArray<TFrEventSideChange>;
  VChange: TFrEventSideChange;
begin
  VChanges := DeriveEventSides(pRepo, pTable);
  if pApply then
  begin
    pRepo.StartTransaction;
    try
      StoreEventSides(pRepo, VChanges);
      pRepo.Commit;
    except
      pRepo.Rollback;
      raise;
    end;
  end;
  for VChange in VChanges do
    case VChange.Kind of
      esAdd: Writeln('+ ', EventSideLine(VChange.Event));
      esUpdate: Writeln('~ ', EventSideLine(VChange.Event), ', was ', VChange.OldSide);
      esRemove: Writeln('- ', VChange.Event.Path, ' (no code any more)');
    end;
  Writeln(Format('%d changes %s; %d set by hand kept', [Length(VChanges), if pApply then 'written' else '(dry run: --apply writes them)',
    CountEventSides(LoadEventSides(pRepo, pTable)).ByHand]));
end;

{ '' or the usage error of the command line. }
function UsageProblem(const pAssignments: TArray<string>): string;
begin
  Result := '';
  if Ord(CommandLineFlag('--list')) + Ord(CommandLineFlag('--set')) + Ord(CommandLineFlag('--derive')) <> 1 then
    Result := 'give one of --list, --set TABLE.FIELD.Event=client|server|both|derived (TABLE.Event for a dataset), --derive [--apply]'
  else if CommandLineFlag('--set') and (pAssignments = nil) then
    Result := '--set needs TABLE.FIELD.Event=client|server|both|derived (TABLE.Event for a dataset)'
  else if (FirstValue('--dfm') <> '') and not CommandLineFlag('--list') then
    Result := '--dfm goes with --list'
  else if (FirstValue('--dfm') <> '') and not TFile.Exists(FirstValue('--dfm')) then
    Result := 'the form does not exist: ' + FirstValue('--dfm');
end;

function RunRepoEventSideVerb(const pPath: string; pJson: Boolean): Integer;
var
  VAssignments, VTables: TArray<string>;
  VError, VTable: string;
  VRepo: TFDConnection;
  VWrites: Boolean;
begin
  VAssignments := CommandLineValues('--set');
  VTables := CommandLineValues('--table');
  VTable := if VTables = nil then '' else VTables[0];
  VWrites := (VAssignments <> nil) or (CommandLineFlag('--derive') and CommandLineFlag('--apply'));
  Result := EXIT_USAGE;
  VError := UsageProblem(VAssignments);
  if VError = '' then
  begin
    Result := EXIT_FAIL;
    if not TFile.Exists(pPath) then
      VError := 'the repository does not exist (run repo init first): ' + pPath;
  end;
  if VError = '' then
    try
      TFrUiNames.Load(EventUiNamesFile); // without the list no warning would be possible: say so
      VRepo := OpenRepository(pPath, not VWrites);
      try
        if VWrites then
          VError := EventSideSchemaNote(VRepo, pPath);
        if VError = '' then
        begin
          if VAssignments <> nil then
            SetSides(VRepo, VAssignments)
          else if CommandLineFlag('--derive') then
            DeriveSides(VRepo, VTable, VWrites)
          else
            ListSides(VRepo, pPath, VTable, pJson);
          Result := EXIT_OK;
        end;
      finally
        VRepo.Free;
      end;
    except
      on E: EFrEventSideError do
      begin
        VError := E.Message;
        Result := EXIT_USAGE;
      end;
      on E: Exception do
        VError := E.Message;
    end;
  if VError <> '' then
    Writeln(ErrOutput, 'repo ', SUB_NAME, ': ', VError);
end;

end.