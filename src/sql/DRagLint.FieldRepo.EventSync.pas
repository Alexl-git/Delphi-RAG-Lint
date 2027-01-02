unit DRagLint.FieldRepo.EventSync;

{ drag-lint 2.9 -- lane FEV29-C: `repo sync-events`, the field events of one form into the repository and from there into other
  forms and data modules, as ONE plan.

  The source is read by DfmReadPlan, of its changes only those that carry event code are kept. They are applied to a copy of
  the repository first, so that the targets are planned with the code as it will be. A target gets a new handler from
  DfmWritePlan and an up-to-date DLFR region from Handlers. A target of the server gets the events of side server and both,
  a target of the client those of side client and both. What a person wrote stays: a handler without the region is reported,
  never changed; nothing is ever removed.
  An event of the dataset itself (BeforePost, ...) belongs to the table; it is offered to a target dataset on the same table,
  never checked. A dataset without one table has a counterpart only when source and target have exactly one that reads the
  same tables, or has the same name and fields.
  Rendering is finished for every target before the first byte is written. The repository is written first, then each target,
  all its files or none. }

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.ChangeSet,
  DRagLint.FieldRepo.DfmRead,
  DRagLint.FieldRepo.DfmReadPlan,
  DRagLint.FieldRepo.DfmWrite,
  DRagLint.FieldRepo.DfmWritePlan,
  DRagLint.FieldRepo.EventSide, // dl:unit DRagLint.FieldRepo.EventSide accepted -- the sides belong to the event sides
  DRagLint.FieldRepo.EventUiUse;

type
  /// <summary>A form or data module that gets the events, and the side it runs on.</summary>
  TFesTarget = record
    /// <summary>The .dfm file.</summary>
    FileName: string;
    /// <summary>EVENT_SIDE_CLIENT or EVENT_SIDE_SERVER.</summary>
    Side: string;
  end;

  /// <summary>What a row of the plan changes.</summary>
  /// <remarks>fesRepository: a repository row. fesNew: a new handler and its event in the form. fesRegion: the generated region
  /// of a handler the form has. fesInfo: only says why nothing is written; always blocked.</remarks>
  TFesKind = (fesRepository, fesNew, fesRegion, fesInfo);

  /// <summary>One change of the plan.</summary>
  /// <remarks>A value type; no ownership.</remarks>
  TFesRow = record
    /// <summary>Id, text and state, as in every change set.</summary>
    Change: TFrChange;
    Kind: TFesKind;
    /// <summary>Index in Targets; -1 = the repository.</summary>
    Target: Integer;
    /// <summary>Index of the change in the plan it is from (read plan or write plan of the target).</summary>
    Inner: Integer;
    /// <summary>fesRegion: the region id.</summary>
    Region: string;
    /// <summary>The events it carries, with side, source and warning; more than one for OnCalcFields and a new row.</summary>
    Events: TArray<TFrEventSide>;
    /// <summary>Names the target does not declare: the code would not compile there. Such a row is unchecked.</summary>
    Missing: TArray<string>;
    /// <summary>Ids of the repository rows this row needs.</summary>
    Requires: TArray<Integer>;
  end;

  /// <summary>What to sync.</summary>
  TFesOptions = record
    /// <summary>The form the events are read from; '' = none, the targets get what the repository holds (2.16).</summary>
    Source: string;
    /// <summary>The dataset of the source form the events are read from; '' = all of them. With one the source form can be a
    /// target too: its other datasets get the events. Without a source form: the dataset of the targets that gets the events.</summary>
    Dataset: string;
    Targets: TArray<TFesTarget>;
    /// <summary>The BDE policy of the targets.</summary>
    Bde: TDfmwBdeRules;
    /// <summary>An open index of the source's project to follow its routines; nil = the unit of the form only. Not owned.</summary>
    Index: TFDConnection;
    /// <summary>2.19: changes the stored code of the source in the working copy before the targets are planned; nil = nothing. The
    /// repository itself never sees it.</summary>
    Prepare: TProc<TFDConnection>;
  end;

  /// <summary>A sync that cannot be planned or a selection that does not fit the plan.</summary>
  EFesError = class(Exception);

/// <summary>The file with which the last sync into a form is taken back.</summary>
/// <param name="pForm">The .dfm file of the target.</param>
/// <returns>A path beside the form.</returns>
function EventSyncJournal(const pForm: string): string;

/// <summary>Gives a form and its unit the bytes they had before the last sync wrote them; both or none. The repository stays as it is.</summary>
/// <param name="pForm">The .dfm file of the target.</param>
/// <param name="pDryRun">True = all checks, nothing is written.</param>
/// <returns>The files.</returns>
/// <exception cref="EFesError">There is no such run, a backup is missing, a file was changed since, or the file it reads was copied here and the
/// run also changed a file of another folder.</exception>
function UndoEventSync(const pForm: string; pDryRun: Boolean = False): TArray<string>;

type

  /// <summary>One planned sync. It keeps a copy of the repository in the temp folder until it is freed.</summary>
  /// <remarks>Not thread-safe. The repository is opened for writing by Apply only.</remarks>
  TEventSync = class  // dl:ok high-response@fcea -- REVIEWED 2026-12-25 FEV29-C: one plan object over the read, write and handler planners; it calls each once
  strict private
  type
    { A target and what was planned for it. }
    TTargetPlan = record
      Write: TDfmwPlan;
      UnitName: string;
      Problem: string; // it cannot be planned at all
      Owners: TArray<TDfmrPair>; // dataset -> owner of the dataset events it can get
    end;
    { What the source form says about an event. }
    TCarried = record
      Codes: TArray<string>; // more than one: two datasets, two codes
      Refused: Boolean;
      procedure Take(const pCode, pBlocked: string);
      function IsClear(const pStored: string): Boolean;
    end;
  strict private
    FRepoPath: string;
    FOptions: TFesOptions;
    FCopyPath: string;
    FCopy: TFDConnection;
    FRead: TDfmrPlan;
    FPlans: TArray<TTargetPlan>;
    FRows: TList<TFesRow>;
    FNotes: TArray<string>;
    FCarried: TDictionary<string, TCarried>;
    FSides: TDictionary<string, TFrEventSide>;
    FPlanId: string;
    FErrors: TArray<string>;
    FAppliedCount: Integer;
    FSource: TFrFormCode;
    FSourceNames: TArray<string>; // Options.Dataset and its fields: of a source form that is a target they get nothing; without a source form only they get something
    procedure CopyRepository;
    procedure ReadSource;
    procedure Observe(const pFact: TDfmrFact);
    procedure CarryDatasetEvents;
    procedure CarryGenerated;
    function DatasetOwner(pIndex: Integer; const pDataset: string): string;
    function IsSourceForm(pIndex: Integer): Boolean;
    function FromRepository: Boolean;
    function IsLeftOut(pIndex: Integer; const pName: string): Boolean;
    procedure NoteOtherSide;
    procedure ReadSourceNames;
    procedure MapDatasets(pIndex: Integer);
    procedure NoteUnplaced(pIndex: Integer; const pTargets: TArray<TDfmrDatasetReport>);
    function IsEventChange(const pItem: TDfmrChangeItem): Boolean;
    procedure LoadSides;
    procedure NoteHomes;
    function EventOf(const pTable, pField, pEvent: string; out pSide: TFrEventSide): Boolean;
    function EventsOfItem(const pItem: TDfmrChangeItem): TArray<TFrEventSide>;
    function IsWanted(const pSide, pTable, pField, pEvent: string): Boolean;
    procedure PlanTarget(pIndex: Integer);
    procedure AddNewHandlers(pIndex: Integer; pForm: TFrFormCode);
    procedure AddRegions(pIndex: Integer; pForm: TFrFormCode);
    procedure AddFieldless(pIndex: Integer);
    function RepositoryRow(const pEvent: TFrEventSide): Integer;
    procedure AddRow(var pRow: TFesRow; pForm: TFrFormCode);
    function RegionEvents(pIndex: Integer; const pForm: TDfmrForm; const pOwner, pEvent: string): TArray<TFrEventSide>;
    procedure AddInfo(pIndex: Integer; const pTarget, pProp, pReason: string);
    procedure MakePlanId;
    function ChosenRows(const pChosen: TArray<TFrChange>): TArray<TFesRow>;
    function RenderTarget(pIndex: Integer; const pRows: TArray<TFesRow>): TArray<TDfmwOutput>;
  public
    /// <summary>Plans a sync; nothing but the temporary copy is written.</summary>
    /// <param name="pRepoPath">The repository file.</param>
    /// <param name="pOptions">Source, targets, policy and index.</param>
    /// <remarks>Passes on EDfmReadError and EDfmWriteError for a source form that cannot be read, and ERepoError for a
    /// repository that cannot be used or a missing list of user interface names. A target that cannot be read is a row that is
    /// blocked, no exception.</remarks>
    constructor Create(const pRepoPath: string; const pOptions: TFesOptions);
    /// <summary>Deletes the temporary copy.</summary>
    destructor Destroy; override;
    /// <summary>The rows as a change set, for a --select file.</summary>
    /// <returns>Direction repo-to-dfm; the ids of Rows.</returns>
    function ChangeSet: TFrChangeSet;
    /// <summary>Writes chosen rows: the repository, then target after target.</summary>
    /// <param name="pChosen">Changes of ChangeSet.</param>
    /// <returns>One line per change and per backup. A target that could not be written is in Errors and unchanged.</returns>
    /// <exception cref="EFesError">A chosen row needs one that was not chosen. Nothing is written.</exception>
    /// <exception cref="EDfmWriteError">A target cannot be rendered. Nothing is written.</exception>
    function Apply(const pChosen: TArray<TFrChange>): TArray<string>;
    /// <summary>The rows in plan order.</summary>
    /// <returns>Repository rows first, then those of each target.</returns>
    function Rows: TArray<TFesRow>;
    /// <summary>Every event of the source form the repository holds after the sync, with its side.</summary>
    /// <returns>In table, field, event order.</returns>
    function Events: TArray<TFrEventSide>;
    /// <summary>Every field and view event of the repository after the sync, other forms' events included.</summary>
    /// <returns>Unsorted.</returns>
    function AllEvents: TArray<TFrEventSide>;
    /// <summary>Changes the last Apply wrote.</summary>
    property AppliedCount: Integer read FAppliedCount;
    /// <summary>The targets.</summary>
    property Options: TFesOptions read FOptions;
    /// <summary>Facts to look at that belong to no row.</summary>
    property Notes: TArray<string> read FNotes;
    /// <summary>Hash of everything the plan was made from: two plans with one id mean the same by every id.</summary>
    property PlanId: string read FPlanId;
    /// <summary>What Apply could not write.</summary>
    property Errors: TArray<string> read FErrors;
  end;

implementation

uses
  System.Math,
  System.StrUtils,
  System.IOUtils,
  System.Hash,
  System.RegularExpressions,
  DRagLint.Core.Encoding,
  DRagLint.FieldRepo.Kinds, // dl:unit DRagLint.FieldRepo.Kinds accepted -- the event columns of the field table
  DRagLint.FieldRepo.Schema, // dl:unit DRagLint.FieldRepo.Schema accepted -- the scope of a field event is a word of the schema
  DRagLint.FieldRepo.DatasetEvents,
  DRagLint.FieldRepo.Handlers,
  DRagLint.FieldRepo.HandlersRegions,
  DRagLint.Refactor.UndoJournal;

const
  JOURNAL_SCHEMA = 'repo-sync-events-undo/1';
  JOURNAL_EXTENSION = '.sync-events-undo.json';
  PAS_EXT = '.pas';
  PLAN_ID_LENGTH = 16; // hex digits
  COL_CALC_BODY = 'CALC_BODY';
  TABLE_LAYOUT_EVENTS = 'DL_LAYOUT_EVENTS';
  TABLE_VIEW_EVENTS = 'DL_GRID_VIEW_EVENTS';
  NOT_CHECKED = 'the names in the stored code are not checked against the forms: give --project, with its index';
  NOT_STORED = 'is not in the repository'; // a warning of the write plan about fields that are none of ours
  REGION_FRONT = 'DLFR ';
  HOME_MARK = '@'; // @form.dataset: the owner of the fields of a dataset without a table
  PAT_ASSIGNED_IN_CODE = '\b%s\s*\.\s*%s\s*:=';

function EventSyncJournal(const pForm: string): string;
begin
  Result := ExpandFileName(pForm) + JOURNAL_EXTENSION;
end;

function UndoEventSync(const pForm: string; pDryRun: Boolean): TArray<string>;
begin
  try
    Result := UndoFromJournal(EventSyncJournal(pForm), JOURNAL_SCHEMA, ubBeside, pDryRun);
  except
    on E: EUndoJournal do
      Exception.RaiseOuterException(EFesError.Create(E.Message));
  end;
end;

{ The key of an event; the table of a grid view event is its form. }
function EventKeyOf(const pTable, pField, pEvent: string): string;
begin
  Result := UpperCase(pTable + #9 + pField + #9 + pEvent);
end;

{ The event a column of DL_FIELDS_INFO holds the code of; '' = it is no event column. }
function EventOfColumn(const pColumn: string): string;
var
  VEvent: TFrEventColumn;
begin
  Result := if SameText(pColumn, COL_CALC_BODY) then EVENT_CALC else '';
  for VEvent in FR_EVENT_COLUMNS do
    if SameText(VEvent.Column, pColumn) then
      Exit(VEvent.Event);
end;

{ Text of a file with one character per byte: offsets and every byte are kept. }
function ByteText(const pBytes: TBytes): string;
var
  VI: Integer;
begin
  SetLength(Result, Length(pBytes));
  for VI := 0 to High(pBytes) do
    Result[VI + 1] := Char(pBytes[VI]);
end;

{ TEventSync }

constructor TEventSync.Create(const pRepoPath: string; const pOptions: TFesOptions);
var
  VI: Integer;
begin
  inherited Create;
  FRepoPath := pRepoPath;
  FOptions := pOptions;
  FRows := TList<TFesRow>.Create;
  FCarried := TDictionary<string, TCarried>.Create;
  FSides := TDictionary<string, TFrEventSide>.Create;
  FSource := if FromRepository then nil else TFrFormCode.Create(pOptions.Source, pOptions.Index);
  ReadSourceNames;
  CopyRepository;
  ReadSource;
  SetLength(FPlans, Length(FOptions.Targets));
  for VI := 0 to High(FOptions.Targets) do
    PlanTarget(VI);
  if FromRepository then
    NoteOtherSide;
  MakePlanId;
end;

destructor TEventSync.Destroy;
begin
  FCopy.Free;
  if FCopyPath <> '' then
    System.SysUtils.DeleteFile(FCopyPath);
  FSource.Free;
  FSides.Free;
  FCarried.Free;
  FRows.Free;
  inherited;
end;

procedure TEventSync.CopyRepository;
begin
  FCopyPath := TPath.Combine(TPath.GetTempPath, 'dl-sync-' + TGuid.NewGuid.ToString.Trim(['{', '}']) + '.dlrepo');
  TFile.WriteAllBytes(FCopyPath, TFile.ReadAllBytes(FRepoPath)); // not Copy: a read-only repository can still be planned
  FCopy := OpenRepository(FCopyPath, False);
end;

procedure TEventSync.TCarried.Take(const pCode, pBlocked: string);
begin
  if TArray.IndexOf<string>(Codes, pCode) < 0 then
    Codes := Codes + [pCode];
  Refused := Refused or (pBlocked <> '');
end;

{ False while it is open which code is meant: a person chooses one of several by putting it into the repository. }
function TEventSync.TCarried.IsClear(const pStored: string): Boolean;
begin
  Result := not Refused and ((Length(Codes) <= 1) or (TArray.IndexOf<string>(Codes, pStored) >= 0));
end;

{ Every value a dataset field or grid column of the source states; the events of them are what a target can get. }
procedure TEventSync.Observe(const pFact: TDfmrFact);
var
  VKey: string;
  VOne: TCarried;
begin
  if EventOfColumn(pFact.Column) = '' then
    Exit;
  VKey := EventKeyOf(pFact.TableName, pFact.FieldName, EventOfColumn(pFact.Column));
  if not FCarried.TryGetValue(VKey, VOne) then
    VOne := Default(TCarried);
  VOne.Take(pFact.Value, pFact.Blocked);
  FCarried.AddOrSetValue(VKey, VOne);
end;

{ The events of the datasets themselves; the field of the key is ''. }
procedure TEventSync.CarryDatasetEvents;
var
  VEvent: TFrDatasetEvent;
  VKey: string;
  VOne: TCarried;
begin
  for VEvent in FRead.DatasetEvents do
  begin
    VKey := EventKeyOf(VEvent.Owner, '', VEvent.Event);
    if not FCarried.TryGetValue(VKey, VOne) then
      VOne := Default(TCarried);
    VOne.Take(VEvent.Code, VEvent.Blocked);
    FCarried.AddOrSetValue(VKey, VOne);
  end;
end;

{ True for a dataset with one table of the database. }
function HasOwnTable(const pReport: TDfmrDatasetReport): Boolean;
begin
  Result := (pReport.TableName <> '') and not IsDatasetHome(pReport.TableName);
end;

{ The owner of the events of a dataset of the form pFormName. }
function OwnerOf(const pReport: TDfmrDatasetReport; const pFormName: string): string;
begin
  Result := if HasOwnTable(pReport) then pReport.TableName else DatasetHomeName(pFormName, pReport.Dataset);
end;

{ A handler of the source that holds a generated region is not read: its code is the repository's already. }
procedure TEventSync.CarryGenerated;
var
  VForm: TDfmrForm;
  VDataset: TDfmrDataset;
  VReport: TDfmrDatasetReport;
  VText, VPas: string;
  VPair: TDfmrPair;

  procedure Carry(const pTable, pColumn, pRegion, pEvent: string);
  var
    VOne: TCarried;
  begin
    VOne := Default(TCarried);
    if VText.Contains(REGION_FRONT + pRegion + ' ') then
      FCarried.TryAdd(EventKeyOf(pTable, pColumn, pEvent), VOne);
  end;

  procedure CarryFields;
  var
    VRef: TDfmrFieldRef;
    VField: TDfmrField;
    VPair: TDfmrPair;
  begin
    for VRef in VReport.Fields do
      for VField in VDataset.Fields do
      begin
        if not SameText(VField.CompName, VRef.CompName) or (VRef.TableName = '') then
          Continue;
        for VPair in VField.Events do
          Carry(VRef.TableName, VRef.Column, VField.CompName + '.' + VPair.Name, VPair.Name);
        if VRef.Kind in [frkCalc, frkInternalCalc] then
          Carry(VRef.TableName, VRef.Column, VDataset.Name + '.' + EVENT_CALC, EVENT_CALC);
      end;
  end;

begin
  VPas := ChangeFileExt(FOptions.Source, PAS_EXT);
  if not TFile.Exists(VPas) then
    Exit;
  VText := ByteText(TSourceFile.ReadAllBytes(VPas));
  if not VText.Contains(REGION_FRONT) then
    Exit;
  VForm := LoadDfmForm(FOptions.Source);
  for VReport in FRead.Datasets do
    for VDataset in VForm.Datasets do
      if SameText(VReport.Dataset, VDataset.Name) then
      begin
        CarryFields;
        for VPair in VDataset.Events do
          Carry(OwnerOf(VReport, VForm.FormName), '', VDataset.Name + '.' + VPair.Name, VPair.Name);
      end;
end;

function TEventSync.DatasetOwner(pIndex: Integer; const pDataset: string): string;
var
  VPair: TDfmrPair;
begin
  Result := '';
  for VPair in FPlans[pIndex].Owners do
    if SameText(VPair.Name, pDataset) then
      Exit(VPair.Value);
end;

function IsSameSet(const pA, pB: TArray<string>): Boolean;
var
  VName: string;
begin
  Result := Length(pA) = Length(pB);
  for VName in pA do
    Result := Result and MatchText(VName, pB);
end;

function FieldNamesOf(const pReport: TDfmrDatasetReport): TArray<string>;
var
  VField: TDfmrFieldRef;
begin
  Result := nil;
  for VField in pReport.Fields do
    Result := Result + [VField.FieldName];
end;

{ True for two datasets without one table that can run the same code: they read the same tables, or they have the same name
  and the same fields. }
function IsCounterpart(const pA, pB: TDfmrDatasetReport): Boolean;
begin
  if HasOwnTable(pA) or HasOwnTable(pB) then
    Exit(False);
  if (pA.JoinTables <> nil) or (pB.JoinTables <> nil) then
    Exit(IsSameSet(pA.JoinTables, pB.JoinTables));
  Result := SameText(pA.Dataset, pB.Dataset) and (pA.Fields <> nil) and IsSameSet(FieldNamesOf(pA), FieldNamesOf(pB));
end;

{ Counterparts of a dataset in a list. }
function CounterpartsOf(const pReport: TDfmrDatasetReport; const pAll: TArray<TDfmrDatasetReport>): TArray<TDfmrDatasetReport>;
var
  VOther: TDfmrDatasetReport;
begin
  Result := nil;
  for VOther in pAll do
    if IsCounterpart(pReport, VOther) then
      Result := Result + [VOther];
end;

function TEventSync.IsSourceForm(pIndex: Integer): Boolean;
begin
  Result := SameText(FOptions.Targets[pIndex].FileName, FOptions.Source);
end;

function TEventSync.FromRepository: Boolean;
begin
  Result := FOptions.Source = '';
end;

{ True for a component or dataset of a target that gets nothing because of Options.Dataset. }
function TEventSync.IsLeftOut(pIndex: Integer; const pName: string): Boolean;
begin
  if FromRepository then
    Result := (FOptions.Dataset <> '') and not MatchText(pName, FSourceNames)
  else
    Result := IsSourceForm(pIndex) and MatchText(pName, FSourceNames);
end;

{ The names Options.Dataset stands for: the dataset and its fields. }
procedure TEventSync.ReadSourceNames;
var
  VDataset: TDfmrDataset;
  VField: TDfmrField;
  VForms: TArray<string>;
  VForm: string;
  VTarget: TFesTarget;
begin
  FSourceNames := nil;
  if FOptions.Dataset = '' then
    Exit;
  VForms := if FromRepository then nil else [FOptions.Source];
  if FromRepository then
    for VTarget in FOptions.Targets do
      VForms := VForms + [VTarget.FileName];
  for VForm in VForms do
    for VDataset in LoadDfmForm(VForm).Datasets do
      if SameText(VDataset.Name, FOptions.Dataset) then
      begin
        FSourceNames := FSourceNames + [VDataset.Name];
        for VField in VDataset.Fields do
          FSourceNames := FSourceNames + [VField.CompName];
      end;
  if FSourceNames = nil then
    raise EFesError.CreateFmt('%s has no dataset %s', [ExtractFileName(VForms[0]), FOptions.Dataset]);
end;

{ Whose dataset events each dataset of a target can get. }
procedure TEventSync.MapDatasets(pIndex: Integer);
var
  VTargets, VSources: TArray<TDfmrDatasetReport>;
  VTarget: TDfmrDatasetReport;
  VPair: TDfmrPair;
begin
  VTargets := nil;
  for VTarget in PlanDfmRead(FCopy, [FOptions.Targets[pIndex].FileName], '').Datasets do
    if not (IsSourceForm(pIndex) and SameText(VTarget.Dataset, FOptions.Dataset)) then
      VTargets := VTargets + [VTarget];
  for VTarget in VTargets do
  begin
    VPair.Name := VTarget.Dataset;
    VPair.Value := if HasOwnTable(VTarget) then VTarget.TableName else '';
    if VPair.Value = '' then
    begin
      VSources := CounterpartsOf(VTarget, FRead.Datasets);
      if (Length(VSources) = 1) and (Length(CounterpartsOf(VTarget, VTargets)) = 1) then
        VPair.Value := OwnerOf(VSources[0], DfmRootName(FOptions.Source));
    end;
    FPlans[pIndex].Owners := FPlans[pIndex].Owners + [VPair];
  end;
  NoteUnplaced(pIndex, VTargets);
end;

{ Says which events of a dataset without one table a target cannot get. }
procedure TEventSync.NoteUnplaced(pIndex: Integer; const pTargets: TArray<TDfmrDatasetReport>);
var
  VEvent: TFrDatasetEvent;
  VPair: TDfmrPair;
  VSource: TDfmrDatasetReport;
  VDone: TArray<string>;
  VIsPlaced: Boolean;
  VCount: Integer;
begin
  VDone := nil;
  for VEvent in FRead.DatasetEvents do
  begin
    if (VEvent.Note = '') or MatchText(VEvent.Owner, VDone) or not IsWanted(FOptions.Targets[pIndex].Side, VEvent.Owner, '', VEvent.Event) then
      Continue;
    VDone := VDone + [VEvent.Owner];
    VIsPlaced := False;
    for VPair in FPlans[pIndex].Owners do
      VIsPlaced := VIsPlaced or SameText(VPair.Value, VEvent.Owner);
    if VIsPlaced then
      Continue;
    VCount := 0;
    for VSource in FRead.Datasets do
      if SameText(VSource.Dataset, VEvent.Dataset) then
        VCount := Length(CounterpartsOf(VSource, pTargets));
    FNotes := FNotes + [Format('%s: the events of %s stay in the repository (%s): %s', [ExtractFileName(FOptions.Targets[pIndex].FileName),
      VEvent.Owner, VEvent.Note, if VCount = 0 then 'no dataset there reads the same tables or has the same name and fields'
      else 'it is not clear which dataset is meant']) ];
  end;
end;

{ True for a change that brings event code; a row insert brings the rest of the row with it. }
function TEventSync.IsEventChange(const pItem: TDfmrChangeItem): Boolean;
var
  VPair: TDfmrPair;
  VIsAggregate: Boolean;
begin
  if pItem.RowTable = TABLE_LAYOUT_EVENTS then
    Exit(pItem.LayoutEvent.Op <> fcoDelete);
  if pItem.RowTable = TABLE_VIEW_EVENTS then
    Exit(pItem.ViewEvent.Op <> fcoDelete);
  if pItem.RowTable = REPO_TABLE_DATASET_EVENTS then
    Exit(True);
  Result := False;
  if (pItem.RowTable <> '') or (pItem.FormName <> '') then
    Exit;
  VIsAggregate := not FCarried.ContainsKey(EventKeyOf(pItem.TableName, pItem.FieldName, EVENT_CALC)); // its CALC_BODY is an expression
  for VPair in pItem.Columns do
    if (EventOfColumn(VPair.Name) <> '') and (Trim(VPair.Value) <> '') then
      Result := Result or not (VIsAggregate and SameText(VPair.Name, COL_CALC_BODY));
end;

procedure TEventSync.LoadSides;
var
  VSide: TFrEventSide;
  VSides: TArray<TFrEventSide>;
begin
  VSides := LoadEventSides(FCopy);
  if FSource <> nil then
    AddFormWarnings(VSides, FSource);
  FSides.Clear;
  for VSide in VSides do
    if SameText(VSide.Scope, REPO_LAYOUT_FIELD) or (VSide.Scope = EVENT_SCOPE_VIEW) or VSide.IsOfDataset then
      FSides.AddOrSetValue(EventKeyOf(VSide.Owner, VSide.Item, VSide.Event), VSide);
end;

function TEventSync.EventOf(const pTable, pField, pEvent: string; out pSide: TFrEventSide): Boolean;
begin
  Result := FSides.TryGetValue(EventKeyOf(pTable, pField, pEvent), pSide);
end;

function TEventSync.EventsOfItem(const pItem: TDfmrChangeItem): TArray<TFrEventSide>;
var
  VPair: TDfmrPair;
  VSide: TFrEventSide;
begin
  Result := nil;
  if pItem.RowTable = REPO_TABLE_DATASET_EVENTS then
  begin
    if EventOf(pItem.DatasetEvent.Row.Owner, '', pItem.DatasetEvent.Row.Event, VSide) then
      Result := [VSide];
    Exit;
  end;
  if pItem.RowTable = TABLE_VIEW_EVENTS then
  begin
    if EventOf(pItem.ViewEvent.Row.FormName, pItem.ViewEvent.Row.ViewName, pItem.ViewEvent.Row.Event, VSide) then
      Result := [VSide];
    Exit;
  end;
  for VPair in pItem.Columns do
    if (EventOfColumn(VPair.Name) <> '') and EventOf(pItem.TableName, pItem.FieldName, EventOfColumn(VPair.Name), VSide) then
      Result := Result + [VSide];
end;

{ A dataset without a table is known by its form and name: no other form can have the same one. }
procedure TEventSync.NoteHomes;
var
  VEvent: TFrEventSide;
  VHomes: TArray<string>;
  VCount: Integer;
begin
  VHomes := nil;
  VCount := 0;
  for VEvent in Events do
    if VEvent.Owner.StartsWith(HOME_MARK) and not VEvent.IsOfDataset then
    begin
      Inc(VCount);
      if not MatchText(VEvent.Owner, VHomes) then
        VHomes := VHomes + [VEvent.Owner];
    end;
  if VCount > 0 then
    FNotes := FNotes + [Format('%d events are of datasets without a table, which only this form has; they go into the repository, not into the targets: %s',
      [VCount, string.Join(', ', VHomes)])];
end;

procedure TEventSync.ReadSource;
var
  VReal: TFDConnection;
  VI: Integer;
  VRow: TFesRow;
  VChecked: TArray<TFrChange>;
begin
  if FromRepository then
  begin
    LoadSides;
    if FOptions.Index = nil then
      FNotes := [NOT_CHECKED];
    Exit;
  end;
  VReal := OpenRepository(FRepoPath, True);
  try
    RegisterDfmrFactObserver(
      procedure(const pFact: TDfmrFact)
      begin
        Observe(pFact);
      end);
    try
      FRead := PlanDfmRead(VReal, [FOptions.Source], FOptions.Dataset);
    finally
      RegisterDfmrFactObserver(nil);
    end;
  finally
    VReal.Free;
  end;
  CarryDatasetEvents;
  CarryGenerated;
  FNotes := FRead.Warnings;
  VChecked := nil;
  for VI := 0 to High(FRead.Items) do
    if IsEventChange(FRead.Items[VI]) and FRead.ChangeSet.Changes[VI].Checked and (FRead.ChangeSet.Changes[VI].Blocked = '') then
      VChecked := VChecked + [FRead.ChangeSet.Changes[VI]];
  if VChecked <> nil then
    ApplyDfmRead(FCopy, FRead, VChecked);
  if Assigned(FOptions.Prepare) then
    FOptions.Prepare(FCopy);
  LoadSides;
  NoteHomes;
  for VI := 0 to High(FRead.Items) do
    if IsEventChange(FRead.Items[VI]) then
    begin
      VRow := Default(TFesRow);
      VRow.Change := FRead.ChangeSet.Changes[VI];
      VRow.Kind := fesRepository;
      VRow.Target := -1;
      VRow.Inner := VI;
      if VRow.Change.Checked then
        VRow.Events := EventsOfItem(FRead.Items[VI]);
      AddRow(VRow, nil);
    end;
end;

function TEventSync.IsWanted(const pSide, pTable, pField, pEvent: string): Boolean;
var
  VEvent: TFrEventSide;
  VOne: TCarried;
begin
  if FromRepository then
    { a field event, or an OnCalcFields that is stored whole; what a table does on a post is not asked for here }
    Exit(((pField <> '') or SameText(pEvent, EVENT_CALC)) and EventOf(pTable, pField, pEvent, VEvent) and (Trim(VEvent.Code) <> '')
      and MatchText(VEvent.Side, [pSide, EVENT_SIDE_BOTH]));
  Result := FCarried.TryGetValue(EventKeyOf(pTable, pField, pEvent), VOne) and EventOf(pTable, pField, pEvent, VEvent)
    and VOne.IsClear(VEvent.Code) and MatchText(VEvent.Side, [pSide, EVENT_SIDE_BOTH]);
end;

{ Id of the checked repository row that brings the code of an event; 0 = the repository has it already. }
function TEventSync.RepositoryRow(const pEvent: TFrEventSide): Integer;
var
  VRow: TFesRow;
  VEvent: TFrEventSide;
begin
  Result := 0;
  for VRow in FRows do
    if VRow.Kind = fesRepository then
      for VEvent in VRow.Events do
        if EventKeyOf(VEvent.Owner, VEvent.Item, VEvent.Event) = EventKeyOf(pEvent.Owner, pEvent.Item, pEvent.Event) then
          Exit(VRow.Change.Id);
end;

{ Numbers a row and adds what the events say about it; pForm = the target's form, nil for the repository. }
procedure TEventSync.AddRow(var pRow: TFesRow; pForm: TFrFormCode);
var
  VEvent: TFrEventSide;
  VName: string;
  VId: Integer;
begin
  pRow.Change.Id := FRows.Count + 1;
  if pForm <> nil then
    for VEvent in pRow.Events do
    begin
      for VName in (if FSource = nil then pForm.NamesOfOthers(VEvent.Code) else pForm.MissingFrom(VEvent.Code, FSource)) do
        if not MatchText(VName, pRow.Missing) then
          pRow.Missing := pRow.Missing + [VName];
      VId := RepositoryRow(VEvent);
      if (VId > 0) and (TArray.IndexOf<Integer>(pRow.Requires, VId) < 0) then
        pRow.Requires := pRow.Requires + [VId];
    end;
  if pRow.Kind <> fesRepository then
    pRow.Change.Checked := (pRow.Change.Blocked = '') and (pRow.Missing = nil);
  if pForm <> nil then
    for VEvent in pRow.Events do
      if VEvent.IsOfDataset then
        pRow.Change.Checked := False; // what a table does on a post is decided per form
  FRows.Add(pRow);
end;

procedure TEventSync.AddInfo(pIndex: Integer; const pTarget, pProp, pReason: string);
var
  VRow: TFesRow;
begin
  VRow := Default(TFesRow);
  VRow.Kind := fesInfo;
  VRow.Target := pIndex;
  VRow.Change.Op := fcoInsert;
  VRow.Change.Target := ExtractFileName(FOptions.Targets[pIndex].FileName) + pTarget;
  VRow.Change.Prop := pProp;
  VRow.Change.Blocked := pReason;
  AddRow(VRow, nil);
end;

{ The new handlers of the write plan; its other changes (properties, columns) are not ours. }
procedure TEventSync.AddNewHandlers(pIndex: Integer; pForm: TFrFormCode);
var
  VPlan: TDfmwPlan;
  VItem: TDfmwItem;
  VRow: TFesRow;
  VSide: TFrEventSide;
  VField, VCode: string;
  VI: Integer;
begin
  VPlan := FPlans[pIndex].Write;
  VCode := if VPlan.Files[0].PasBytes = nil then '' else ScanPascal(ByteText(VPlan.Files[0].PasBytes)).Code;
  for VI := 0 to High(VPlan.Items) do
  begin
    VItem := VPlan.Items[VI];
    if (VItem.Action <> dwaEvent) or (VItem.Requires <> nil) or IsLeftOut(pIndex, VItem.Component) then
      Continue;
    VRow := Default(TFesRow);
    VRow.Kind := fesNew;
    VRow.Target := pIndex;
    VRow.Inner := VI;
    VRow.Change := VPlan.ChangeSet.Changes[VI];
    if VItem.CalcFields = nil then
      VItem.CalcFields := [VItem.FieldName];
    for VField in VItem.CalcFields do
      if EventOf(VItem.TableName, VField, VItem.PropName, VSide) then
        VRow.Events := VRow.Events + [VSide];
    if (VRow.Change.Blocked = '') and TRegEx.IsMatch(VCode, NamePattern(Format(PAT_ASSIGNED_IN_CODE, [VItem.Component, VItem.PropName])), [roIgnoreCase]) then
      VRow.Change.Blocked := 'the unit assigns ' + VItem.Component + '.' + VItem.PropName + ' in code: that handler is the one that runs';
    AddRow(VRow, pForm);
  end;
end;

{ The events behind the region `<owner>.<event>`: one of a field, or those of the calculated fields of a dataset. }
function TEventSync.RegionEvents(pIndex: Integer; const pForm: TDfmrForm; const pOwner, pEvent: string): TArray<TFrEventSide>;
var
  VReport: TDfmrDatasetReport;
  VDataset: TDfmrDataset;
  VField: TDfmrField;
  VSide: TFrEventSide;
  VIsOwner: Boolean;
  VOwner: string;
begin
  Result := nil;
  VOwner := DatasetOwner(pIndex, pOwner);
  if (VOwner <> '') and IsWanted(FOptions.Targets[pIndex].Side, VOwner, '', pEvent) and EventOf(VOwner, '', pEvent, VSide) then
  begin
    Result := [VSide];
    Exit;
  end;
  for VReport in FPlans[pIndex].Write.Datasets do
    for VDataset in pForm.Datasets do
    begin
      if not SameText(VDataset.Name, VReport.Dataset) then
        Continue;
      for VField in VDataset.Fields do
      begin
        VIsOwner := SameText(VField.CompName, pOwner) or (SameText(VDataset.Name, pOwner) and (VField.Kind in [frkCalc, frkInternalCalc]));
        if VIsOwner and IsWanted(FOptions.Targets[pIndex].Side, VReport.TableName, VField.FieldName, pEvent)
          and EventOf(VReport.TableName, VField.FieldName, pEvent, VSide) then
          Result := Result + [VSide];
      end;
    end;
end;

{ The generated regions of handlers the form has; a handler written by hand is a blocked row. }
procedure TEventSync.AddRegions(pIndex: Integer; pForm: TFrFormCode);
var
  VOptions: TFrhOptions;
  VItem: TFrhItem;
  VPlan: TFrhPlan;
  VRow: TFesRow;
  VForm: TDfmrForm;
  VOwner, VEvent: string;
begin
  VOptions := Default(TFrhOptions);
  VOptions.KeepHandCode := True;
  VOptions.DatasetOwner :=
    function(pDataset: string): string
    begin
      Result := DatasetOwner(pIndex, pDataset);
    end;
  VOptions.Wanted :=
    function(const pTable, pField, pEvent: string): Boolean
    begin
      Result := IsWanted(FOptions.Targets[pIndex].Side, pTable, pField, pEvent);
    end;
  if FPlans[pIndex].Write.Files[0].PasBytes = nil then
    Exit; // a form without a unit has no handler
  try
    VPlan := PlanHandlersWith(FCopy, FOptions.Targets[pIndex].FileName, VOptions);
  except
    on E: EDlfrError do
    begin
      FNotes := FNotes + [ExtractFileName(FOptions.Targets[pIndex].FileName) + ': the handlers it has are not compared: ' + E.Message];
      Exit;
    end;
  end;
  VForm := LoadDfmForm(FOptions.Targets[pIndex].FileName);
  for VItem in VPlan.Items do
  begin
    if IsLeftOut(pIndex, VItem.RegionId.Substring(0, Max(0, VItem.RegionId.LastIndexOf('.')))) then
      Continue;
    if VItem.State not in [fhsInserted, fhsUpdated, fhsRefused] then
    begin
      if (VItem.State = fhsSkipped) and VItem.Target.Contains('.') then // a handler or unit; `assign one` names a component
        FNotes := FNotes + [Format('%s %s: %s', [ExtractFileName(FOptions.Targets[pIndex].FileName), VItem.RegionId, VItem.Reason])];
      Continue;
    end;
    VOwner := VItem.RegionId.Substring(0, VItem.RegionId.LastIndexOf('.'));
    VEvent := VItem.RegionId.Substring(VItem.RegionId.LastIndexOf('.') + 1);
    VRow := Default(TFesRow);
    VRow.Kind := fesRegion;
    VRow.Target := pIndex;
    VRow.Region := VItem.RegionId;
    VRow.Change.Op := fcoUpdate;
    VRow.Change.Target := ExtractFileName(FOptions.Targets[pIndex].FileName) + ' ' + VOwner;
    VRow.Change.Prop := VEvent;
    VRow.Change.OldValue := VItem.Target;
    VRow.Change.NewValue := if VItem.State = fhsInserted then 'the stored code in a new region' else 'the stored code in its region';
    if VItem.State = fhsRefused then
      VRow.Change.Blocked := VItem.Reason;
    VRow.Events := RegionEvents(pIndex, VForm, VOwner, VEvent);
    AddRow(VRow, pForm);
  end;
end;

{ A dataset on a table of the events that has no persistent field: there is nothing to give a handler to. }
procedure TEventSync.AddFieldless(pIndex: Integer);
var
  VReport: TDfmrDatasetReport;
  VCount: Integer;
  VKind: TFrFieldKind;
  VSide: TFrEventSide;
begin
  for VReport in FPlans[pIndex].Write.Datasets do
  begin
    VCount := 0;
    for VKind := Low(TFrFieldKind) to High(TFrFieldKind) do
      Inc(VCount, VReport.Counts[VKind]);
    if (VCount = 0) and (VReport.TableName <> '') and not IsLeftOut(pIndex, VReport.Dataset) then
      for VSide in Events do
        if SameText(VSide.Owner, VReport.TableName) and not VSide.IsOfDataset and IsWanted(FOptions.Targets[pIndex].Side, VSide.Owner, VSide.Item, VSide.Event) then
        begin
          AddInfo(pIndex, ' ' + VReport.Dataset, '', 'the dataset has no persistent fields: repo write-dfm --names adds them');
          Break;
        end;
  end;
end;

procedure TEventSync.PlanTarget(pIndex: Integer);
var
  VRules: TDfmwEventRules;
  VForm: TFrFormCode;
  VWarning, VSide: string;
begin
  VSide := FOptions.Targets[pIndex].Side;
  VRules.BinaryForms := True;
  VRules.DatasetOwner :=
    function(pDataset: string): string
    begin
      Result := DatasetOwner(pIndex, pDataset);
    end;
  VRules.Wanted :=
    function(const pTable, pField, pEvent: string): Boolean
    begin
      Result := IsWanted(VSide, pTable, pField, pEvent);
    end;
  VForm := nil;  // dl:ok overwrite-before-read@b616 -- REVIEWED 2026-12-25 FEV29-C: false finding, the finally block reads it when the plan raises
  try
    try
      MapDatasets(pIndex);
      FPlans[pIndex].Write := PlanDfmWriteEvents(FCopy, [FOptions.Targets[pIndex].FileName], FOptions.Bde, VRules);
      VForm := TFrFormCode.Create(FOptions.Targets[pIndex].FileName, if FromRepository then FOptions.Index else nil);
      AddNewHandlers(pIndex, VForm);
      AddRegions(pIndex, VForm);
      AddFieldless(pIndex);
      for VWarning in FPlans[pIndex].Write.Warnings do
        if not VWarning.EndsWith(NOT_STORED) then
          FNotes := FNotes + [VWarning];
    finally
      VForm.Free;
    end;
  except
    on E: EDfmWriteError do
      FPlans[pIndex].Problem := E.Message;
    on E: EDfmReadError do
      FPlans[pIndex].Problem := E.Message;
  end;
  if FPlans[pIndex].Problem <> '' then
    AddInfo(pIndex, '', '', FPlans[pIndex].Problem);
end;

{ Without a source form nobody sees which events the side keeps out of a target. }
procedure TEventSync.NoteOtherSide;
var
  VEvent: TFrEventSide;
  VReport: TDfmrDatasetReport;
  VNames: TArray<string>;
  VI: Integer;
begin
  for VI := 0 to High(FPlans) do
  begin
    VNames := nil;
    for VReport in FPlans[VI].Write.Datasets do
      if not IsLeftOut(VI, VReport.Dataset) then
        for VEvent in Events do
          if SameText(VEvent.Owner, VReport.TableName) and not VEvent.IsOfDataset and not MatchText(VEvent.Side, [FOptions.Targets[VI].Side, EVENT_SIDE_BOTH])
            and not MatchText(VEvent.Path, VNames) then
            VNames := VNames + [VEvent.Path];
    if VNames <> nil then
      FNotes := FNotes + [Format('%s is a %s form and does not get the events of the other side: %s',
        [ExtractFileName(FOptions.Targets[VI].FileName), FOptions.Targets[VI].Side, string.Join(', ', VNames)])];
  end;
end;

procedure TEventSync.MakePlanId;
var
  VText: TStringBuilder;
  VPlan: TTargetPlan;
  VRow: TFesRow;
  VEvent: TFrEventSide;
  VFile: string;
begin
  VText := TStringBuilder.Create;
  try
    VText.Append(FOptions.Dataset).Append(#10);
    for VFile in [FOptions.Source, ChangeFileExt(FOptions.Source, PAS_EXT)] do
      if TFile.Exists(VFile) then
        VText.Append(THashSHA2.GetHashStringFromFile(VFile)).Append(#10);
    for VPlan in FPlans do
      VText.Append(VPlan.Write.PlanId).Append(VPlan.Problem).Append(#10);
    VText.Append(RenderChangeSetJson(ChangeSet)).Append(#10);
    for VRow in FRows do
      for VEvent in VRow.Events do
        VText.Append(VEvent.Path).Append(VEvent.Side).Append(VEvent.Code).Append(#10);
    FPlanId := THashSHA2.GetHashString(VText.ToString).Substring(0, PLAN_ID_LENGTH);
  finally
    VText.Free;
  end;
end;

function TEventSync.ChangeSet: TFrChangeSet;
var
  VRow: TFesRow;
begin
  Result.Direction := fdRepoToDfm;
  Result.Changes := nil;
  for VRow in FRows do
    Result.Changes := Result.Changes + [VRow.Change];
end;

function TEventSync.Rows: TArray<TFesRow>;
begin
  Result := FRows.ToArray;
end;

function TEventSync.Events: TArray<TFrEventSide>;
var
  VStored, VSide: TFrEventSide;
  VOne: TCarried;
begin
  Result := nil;
  for VStored in LoadEventSides(FCopy) do // for the order; FSides has the warnings of the form too
    if FromRepository then
    begin
      if SameText(VStored.Scope, REPO_LAYOUT_FIELD) and not VStored.IsOfDataset and EventOf(VStored.Owner, VStored.Item, VStored.Event, VSide) then
        Result := Result + [VSide];
    end
    else if (SameText(VStored.Scope, REPO_LAYOUT_FIELD) or VStored.IsOfDataset) and FCarried.TryGetValue(EventKeyOf(VStored.Owner, VStored.Item, VStored.Event), VOne)
      and EventOf(VStored.Owner, VStored.Item, VStored.Event, VSide) and VOne.IsClear(VSide.Code) then
      Result := Result + [VSide];
end;

function TEventSync.AllEvents: TArray<TFrEventSide>;
begin
  Result := FSides.Values.ToArray;
end;

function TEventSync.ChosenRows(const pChosen: TArray<TFrChange>): TArray<TFesRow>;
var
  VChange, VOther: TFrChange;
  VNeeded: Integer;
  VFound: Boolean;
begin
  Result := nil;
  for VChange in pChosen do
  begin
    for VNeeded in FRows[VChange.Id - 1].Requires do
    begin
      VFound := False;
      for VOther in pChosen do
        VFound := VFound or (VOther.Id = VNeeded);
      if not VFound then
        raise EFesError.CreateFmt('change %d needs change %d (select it too): the code has to be in the repository', [VChange.Id, VNeeded]);
    end;
    Result := Result + [FRows[VChange.Id - 1]];
  end;
end;

{ The new files of a target: first the new handlers, then the regions over that unit text. }
function TEventSync.RenderTarget(pIndex: Integer; const pRows: TArray<TFesRow>): TArray<TDfmwOutput>;
var
  VRow: TFesRow;
  VChosen: TArray<TFrChange>;
  VOptions: TFrhOptions;
  VFile: TDfmwFile;
  VOutput: TDfmwOutput;
  VUnit, VI: Integer;
  VPlan: TFrhPlan;
begin
  VChosen := nil;
  VOptions := Default(TFrhOptions);
  for VRow in pRows do
    if VRow.Target = pIndex then
      if VRow.Kind = fesNew then
        VChosen := VChosen + [FPlans[pIndex].Write.ChangeSet.Changes[VRow.Inner]]
      else if VRow.Kind = fesRegion then
        VOptions.Regions := VOptions.Regions + [VRow.Region];
  Result := if VChosen = nil then nil else RenderDfmWrite(FPlans[pIndex].Write, VChosen);
  if VOptions.Regions = nil then
    Exit;
  VFile := FPlans[pIndex].Write.Files[0];
  VUnit := -1;
  for VI := 0 to High(Result) do
    if SameText(Result[VI].FileName, VFile.PasName) then
      VUnit := VI;
  if VUnit < 0 then
  begin
    VOutput.FileName := VFile.PasName;
    VOutput.OldBytes := VFile.PasBytes;
    VOutput.NewBytes := VFile.PasBytes;
    VUnit := Length(Result);
    Result := Result + [VOutput];
  end;
  VOptions.KeepHandCode := True;
  VOptions.DatasetOwner :=
    function(pDataset: string): string
    begin
      Result := DatasetOwner(pIndex, pDataset);
    end;
  VOptions.UnitText := ByteText(Result[VUnit].NewBytes);
  VOptions.Wanted :=
    function(const pTable, pField, pEvent: string): Boolean
    begin
      Result := IsWanted(FOptions.Targets[pIndex].Side, pTable, pField, pEvent);
    end;
  VPlan := PlanHandlersWith(FCopy, FOptions.Targets[pIndex].FileName, VOptions);
  Result[VUnit].NewBytes := TEncoding.ASCII.GetBytes(VPlan.NewText); // PlanHandlers refuses a unit that is not ASCII
end;

function TEventSync.Apply(const pChosen: TArray<TFrChange>): TArray<string>;
var
  VRows: TArray<TFesRow>;
  VRow: TFesRow;
  VOutputs: TArray<TArray<TDfmwOutput>>;
  VRead: TArray<TFrChange>;
  VRepo: TFDConnection;
  VBackup: string;
  VBackups: TArray<string>;
  VI: Integer;
begin
  Result := nil;
  FErrors := nil;
  FAppliedCount := 0;
  VRows := ChosenRows(pChosen);
  SetLength(VOutputs, Length(FOptions.Targets));
  for VI := 0 to High(VOutputs) do
    VOutputs[VI] := RenderTarget(VI, VRows);
  VRead := nil;
  for VRow in VRows do
    if VRow.Kind = fesRepository then
    begin
      VRead := VRead + [FRead.ChangeSet.Changes[VRow.Inner]];
      Result := Result + ['repository: ' + ApplyLogLine(VRow.Change)];
    end;
  if VRead <> nil then
  begin
    VRepo := OpenRepository(FRepoPath, False);
    try
      ApplyDfmRead(VRepo, FRead, VRead);
    finally
      VRepo.Free;
    end;
    FAppliedCount := Length(VRead);
  end;
  for VI := 0 to High(VOutputs) do
    if VOutputs[VI] <> nil then
      try
        VBackups := WriteOutputs(VOutputs[VI]);
        try
          WriteUndoJournal(EventSyncJournal(FOptions.Targets[VI].FileName), JOURNAL_SCHEMA, VOutputs[VI], VBackups);
        except
          WriteOutputs(ReversedOutputs(VOutputs[VI])); // without the journal there would be no way back
          raise;
        end;
        for VRow in VRows do
          if VRow.Target = VI then
          begin
            Inc(FAppliedCount);
            Result := Result + [VRow.Change.Target + ' ' + VRow.Change.Prop + ': ' + ApplyLogLine(VRow.Change)];
          end;
        for VBackup in VBackups do
          Result := Result + ['backup ' + VBackup];
      except
        on E: Exception do
          FErrors := FErrors + [ExtractFileName(FOptions.Targets[VI].FileName) + ' was not written: ' + E.Message];
      end;
end;

end.