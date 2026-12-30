unit DRagLint.CLI.RepoGridRead;

{ drag-lint 1.60 lane FR-READ -- `repo read-grid`: the columns of the TcxGridDBTableView and TDBGrid views of a form
  into the field repository (PLAN-160 item 5; owner defaults Q160-3 A: Caption, FieldName, Width, editor class and its
  Properties.* lines, event NAMES; Q160-6 A: an unbound column becomes a graphic / text entry of its table).
  DRagLint.CLI.Repo resolves the repository path and dispatches here in ONE line; the flags are read from the command
  line (ParseArgs accepts every flag of the contract). Reader: DRagLint.FieldRepo.GridRead; plan / apply:
  DRagLint.FieldRepo.GridReadPlan; the dataset -> table resolver is read-dfm's (DRagLint.FieldRepo.DfmReadPlan, through GridDatasetTables).
  Contract: C:\TEMP\claude\lanes\v160\CONTRACTS.md section 4. The DFM is only READ. }

interface

uses
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.GridColumnEvents,
  DRagLint.FieldRepo.GridReadPlan;

const
  /// <summary>This unit's part of the `repo` sub-verb list in the "use one of" message.</summary>
  /// <remarks>Starts with ', '.</remarks>
  REPO_GRIDREAD_SUBS = ', read-grid';

/// <summary>True for the sub-verb this unit runs: read-grid.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True when RunRepoGridReadVerb handles it.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.DispatchRepo (DRagLint.CLI.Repo.pas), DRagLint.CLI.Repo.IsGridLaneSub (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: SameText(pSub, SUB_READ_GRID)</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsRepoGridReadSub(const pSub: string): Boolean;

/// <summary>Runs `repo read-grid --dfm FILE [--unit FILE] [--from VIEW] [--apply | --select FILE] [--dry-run]
/// [--json]`.</summary>
/// <param name="pSub">The sub-verb, for messages.</param>
/// <param name="pPath">The repository file (already resolved from --repo / --project).</param>
/// <param name="pJson">--json: ONE object on stdout (verb, mode, plan, form, dfm, views, changeSet, applied, written,
/// backups, warnings; CONTRACTS.md section 4) instead of text.</param>
/// <returns>0 = ok (a dry run and a read without changes included); 1 = a missing repository or DFM, a DFM that
/// cannot be read, a --from view the form does not have or that is not a TcxGridDBTableView / TDBGrid, a repository
/// below schema 6, a failed write; 2 = a usage error: no --dfm, a --select file that does not exist, has no
/// `# plan ID` line, names another plan or an unknown / blocked id (nothing is written).</returns>
/// <remarks>
/// No --from = every TcxGridDBTableView and TDBGrid of the form. The default is a DRY RUN: the repository
/// does not change. --apply writes every checked change, --select exactly the ids its file names; --dry-run wins
/// over both. Before the first write the repository file is copied to `REPO.before-read-grid-yyyymmdd-hhnnss`.
/// --unit is accepted and not read (a grid read needs only the DFM). Not thread-safe; reads ParamStr.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.DispatchRepo (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: DRagLint.CLI.RepoGridRead.ReadOptions, DRagLint.CLI.RepoGridRead.RunOptions, Writeln</para>
/// <para>Returns: EXIT_USAGE; RunOptions(pPath, VOptions); if E is EFrChangeSetError then EXIT_USAGE</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DRagLint.CLI.RepoGridRead.ReadOptions"/>
/// <seealso cref="DRagLint.CLI.RepoGridRead.RunOptions"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRepoGridReadVerb(const pSub, pPath: string; pJson: Boolean): Integer;

/// <summary>Which repository table each dataset of a form maps to, as `repo read-dfm` resolves it: read-grid and (1.67
/// TT-2) write-grid ask this one resolver.</summary>
/// <param name="pConn">An open repository connection (read-only is enough).</param>
/// <param name="pDfmFile">The DFM (absolute path); the unit beside it is read for CopyDataSet links when it exists.</param>
/// <param name="pWarnings">Receives one line when the resolver fails.</param>
/// <returns>One pair per dataset of the form: its table (TableName, UpdateTableName, the one table of its SQL, the table
/// its CopyDataSet / AttachedTo link reaches) or, on a schema-9 repository, its dataset home `@Form.Dataset` when it has
/// no table; '' = unresolved. Empty when the resolver failed.</returns>
/// <remarks>
/// Reads only. A resolver error is not raised: it becomes the warning. Lives in the CLI layer so that
/// DRagLint.FieldRepo.GridReadPlan stays free of the DFM-read units (and of the tree-sitter libraries they link).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoGridWrite.ResolvedTable (DRagLint.CLI.RepoGridWrite.pas)</para>
/// <para>Calls: DRagLint.CLI.RepoGridRead.GridDatasetTables/4</para>
/// <para>Returns: GridDatasetTables(pConn, pDfmFile, pWarnings, VUnused)</para>
/// <para>Overload 1 of 2</para>
/// <para>Directives: overload</para>
/// <seealso cref="DRagLint.CLI.RepoGridRead.GridDatasetTables"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function GridDatasetTables(pConn: TFDConnection; const pDfmFile: string;
  var pWarnings: TArray<string>): TArray<TFrDatasetTable>; overload;

/// <summary>1.71 TTCOLEVENTS: GridDatasetTables, and the DL_LAYOUT_EVENTS changes (the column events,
/// DRagLint.FieldRepo.GridColumnEvents) the same read planned, so that `repo read-grid` stores what `repo read-dfm` does.</summary>
/// <param name="pConn">An open repository connection.</param>
/// <param name="pDfmFile">The DFM.</param>
/// <param name="pWarnings">Gets the resolver error, if any.</param>
/// <param name="pColumnEvents">Receives the changes, every view of the form; nil when the resolver failed.</param>
/// <param name="pCaptions">2.14: receives the DISPLAY_LABEL changes of the fields the repository has a row for.</param>
/// <returns>As the other overload.</returns>
function GridDatasetTables(pConn: TFDConnection; const pDfmFile: string; var pWarnings: TArray<string>;
  out pColumnEvents: TArray<TFrLayoutEventChange>; out pCaptions: TArray<TFrFieldCaptionChange>): TArray<TFrDatasetTable>; overload;

implementation

uses
  DRagLint.Core.CmdArgs, DRagLint.Core.Encoding, { TSourceFile }
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.ChangeSet,
  DRagLint.FieldRepo.GridModel,
  DRagLint.FieldRepo.GridRead,
  DRagLint.FieldRepo.GridViewEvents,
  DRagLint.FieldRepo.GridViewEventRead,
  DRagLint.FieldRepo.DfmReadPlan;

const
  SUB_READ_GRID = 'read-grid';
  PROP_FIELD_CAPTION = 'DISPLAY_LABEL';
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  VERB_NAME = 'read-grid';
  DRY_RUN_LINE = 'dry run: nothing written (add --apply, or --select <file> with the # plan line and the ids, to write)';
  BACKUP_MARK = '.before-read-grid-';
  BACKUP_STAMP = 'yyyymmdd-hhnnss';

type
  TRunOptions = record
    DfmFile: string;
    UnitFile: string;
    ViewName: string;
    SelectFile: string;
    Write: Boolean;
    Json: Boolean;
    function Mode: string;
  end;

function TRunOptions.Mode: string;
begin
  Result := if not Write then 'dry-run' else if SelectFile <> '' then 'select' else 'apply';
end;

function IsRepoGridReadSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_READ_GRID);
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

function CommandLineValue(const pFlag: string): string;
var
  VI: Integer;
begin
  Result := '';
  for VI := 1 to ParamCount - 1 do
    if SameText(ParamStr(VI), pFlag) then
      Exit(ParamStr(VI + 1));
end;

function ReadOptions(pJson: Boolean; out pError: string): TRunOptions;
begin
  pError := '';
  Result := Default(TRunOptions);
  Result.Json := pJson;
  Result.DfmFile := CommandLineValue('--dfm');
  Result.UnitFile := CommandLineValue('--unit');
  Result.ViewName := CommandLineValue('--from');
  Result.SelectFile := CommandLineValue('--select');
  Result.Write := (CommandLineFlag('--apply') or (Result.SelectFile <> '')) and not CommandLineFlag('--dry-run');
  if Result.DfmFile = '' then
    pError := 'give the form: --dfm <file.dfm>'
  else if (Result.SelectFile <> '') and not TFile.Exists(Result.SelectFile) then
    pError := 'the --select file does not exist: ' + Result.SelectFile;
end;

function GridDatasetTables(pConn: TFDConnection; const pDfmFile: string;
  var pWarnings: TArray<string>): TArray<TFrDatasetTable>;
var
  VUnused: TArray<TFrLayoutEventChange>;
  VNoCaptions: TArray<TFrFieldCaptionChange>;
begin
  Result := GridDatasetTables(pConn, pDfmFile, pWarnings, VUnused, VNoCaptions);
end;

function GridDatasetTables(pConn: TFDConnection; const pDfmFile: string; var pWarnings: TArray<string>;
  out pColumnEvents: TArray<TFrLayoutEventChange>; out pCaptions: TArray<TFrFieldCaptionChange>): TArray<TFrDatasetTable>;
var
  VChange: TFrChange;
  VCaption: TFrFieldCaptionChange;
  VPlan: TDfmrPlan;
  VReport: TDfmrDatasetReport;
  VPair: TFrDatasetTable;
  VItem: TDfmrChangeItem;
begin
  Result := nil;
  pColumnEvents := nil;
  pCaptions := nil;
  try
    VPlan := PlanDfmRead(pConn, [pDfmFile], '');
  except
    on E: Exception do
    begin
      pWarnings := pWarnings + ['the datasets'' tables were not resolved (' + E.Message + '): no unbound entry is stored'];
      Exit;
    end;
  end;
  for VReport in VPlan.Datasets do
  begin
    VPair.Dataset := VReport.Dataset;
    VPair.TableName := VReport.TableName;
    Result := Result + [VPair];
  end;
  for VItem in VPlan.Items do
    if VItem.RowTable = REPO_TABLE_LAYOUT_EVENTS then
      pColumnEvents := pColumnEvents + [VItem.LayoutEvent];
  for VChange in VPlan.ChangeSet.Changes do
  begin
    if (VChange.Prop <> PROP_FIELD_CAPTION) or (VChange.Op <> fcoUpdate) or (VChange.Blocked <> '')
      or (VPlan.Items[VChange.Id - 1].FormName <> '') then
      Continue;
    VCaption.TableName := VPlan.Items[VChange.Id - 1].TableName;
    VCaption.FieldName := VPlan.Items[VChange.Id - 1].FieldName;
    VCaption.OldValue := VChange.OldValue;
    VCaption.NewValue := VChange.NewValue;
    VCaption.Checked := VChange.Checked;
    pCaptions := pCaptions + [VCaption];
  end;
end;

function ChosenChanges(const pPlan: TFrGridReadPlan; const pSelectFile: string): TArray<TFrChange>;
begin
  Result := if pSelectFile = '' then GridReadDefaultChanges(pPlan) else SelectGridRead(pPlan, TSourceFile.ReadAllLines(pSelectFile));
end;

function BackupRepository(const pPath: string): string;
var
  VStamp: string;
  VN: Integer;
begin
  VStamp := FormatDateTime(BACKUP_STAMP, Now);
  Result := pPath + BACKUP_MARK + VStamp;
  VN := 1;
  while TFile.Exists(Result) do
  begin
    Inc(VN);
    Result := pPath + BACKUP_MARK + VStamp + '-' + IntToStr(VN);
  end;
  TFile.Copy(pPath, Result);
end;

function ColumnJson(const pColumn: TFrGridColumnInfo): TJSONObject;
var
  VEvents: TJSONArray;
  VEvent: TFrColumnEvent;
begin
  Result := TJSONObject.Create;
  Result.AddPair('column', pColumn.Column.ColumnName);
  Result.AddPair('index', TJSONNumber.Create(pColumn.Column.ColumnIndex));
  Result.AddPair('field', pColumn.Column.FieldName);
  Result.AddPair('caption', pColumn.Caption);
  Result.AddPair('width', TJSONNumber.Create(pColumn.Width));
  Result.AddPair('container', pColumn.ContainerName);
  Result.AddPair('rowIndex', TJSONNumber.Create(pColumn.RowIndex));
  Result.AddPair('colIndex', TJSONNumber.Create(pColumn.ColIndex));
  Result.AddPair('layout', pColumn.Layout);
  Result.AddPair('propertiesClass', pColumn.Column.PropertiesClassName);
  Result.AddPair('properties', pColumn.Column.Properties);
  VEvents := TJSONArray.Create;
  Result.AddPair('events', VEvents);
  for VEvent in pColumn.Events do
    VEvents.AddElement(TJSONObject.Create.AddPair('event', VEvent.Event).AddPair('handler', VEvent.Handler));
  Result.AddPair('unbound', FrUnboundKindName(pColumn.UnboundKind));
end;

function ContainerJson(const pContainer: TFrGridContainer): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', pContainer.Name);
  Result.AddPair('kind', if pContainer.Kind = fckBand then 'band' else 'group');
  Result.AddPair('index', TJSONNumber.Create(pContainer.Index));
  Result.AddPair('parent', pContainer.ParentName);
  Result.AddPair('caption', pContainer.Caption);
  Result.AddPair('width', TJSONNumber.Create(pContainer.Width));
  Result.AddPair('properties', pContainer.Properties);
end;

function ViewEventJson(const pEvent: TFrViewEvent): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('view', pEvent.ViewName);
  Result.AddPair('event', pEvent.Event);
  Result.AddPair('table', pEvent.TableName);
  Result.AddPair('code', pEvent.Code);
  Result.AddPair('names', pEvent.Names);
end;

function ViewsJson(const pForm: TFrGridReadForm): TJSONArray;
var
  VView: TFrGridReadView;
  VItem: TJSONObject;
  VColumns, VContainers: TJSONArray;
  VColumn: TFrGridColumnInfo;
  VContainer: TFrGridContainer;
begin
  Result := TJSONArray.Create;
  for VView in pForm.Views do
  begin
    VItem := TJSONObject.Create;
    Result.AddElement(VItem);
    VItem.AddPair('view', VView.ViewName);
    VItem.AddPair('class', FrViewClassName(VView.ViewClass));
    VItem.AddPair('dataset', VView.Dataset);
    VItem.AddPair('table', VView.TableName);
    VColumns := TJSONArray.Create;
    VItem.AddPair('columns', VColumns);
    for VColumn in VView.Columns do
      VColumns.AddElement(ColumnJson(VColumn));
    VContainers := TJSONArray.Create;
    VItem.AddPair('containers', VContainers);
    for VContainer in VView.Containers do
      VContainers.AddElement(ContainerJson(VContainer));
  end;
end;

procedure PrintJson(const pPlan: TFrGridReadPlan; const pOptions: TRunOptions; pApplied: Integer; const pBackup: string);
var
  VRoot: TJSONObject;
  VBackups, VWarnings, VEvents: TJSONArray;
  VLine: string;
  VEvent: TFrViewEvent;
begin
  VRoot := TJSONObject.Create;
  try
    VRoot.AddPair('verb', VERB_NAME);
    VRoot.AddPair('mode', pOptions.Mode);
    VRoot.AddPair('plan', pPlan.PlanId);
    VRoot.AddPair('form', pPlan.Form.FormName);
    VRoot.AddPair('dfm', pPlan.Form.DfmFile);
    VRoot.AddPair('views', ViewsJson(pPlan.Form));
    VEvents := TJSONArray.Create;
    VRoot.AddPair('viewEvents', VEvents);
    for VEvent in pPlan.Form.ViewEvents do
      VEvents.AddElement(ViewEventJson(VEvent));
    VRoot.AddPair('changeSet', TJSONObject.ParseJSONValue(RenderChangeSetJson(pPlan.ChangeSet)));
    VRoot.AddPair('applied', TJSONNumber.Create(pApplied));
    VRoot.AddPair('written', TJSONBool.Create(pApplied > 0));
    VBackups := TJSONArray.Create;
    VRoot.AddPair('backups', VBackups);
    if pBackup <> '' then
      VBackups.Add(pBackup);
    VWarnings := TJSONArray.Create;
    VRoot.AddPair('warnings', VWarnings);
    for VLine in pPlan.Warnings do
      VWarnings.Add(VLine);
    Writeln(VRoot.ToJSON);
  finally
    VRoot.Free;
  end;
end;

procedure PrintText(const pPlan: TFrGridReadPlan; const pOptions: TRunOptions; pApplied: Integer; const pBackup: string);
var
  VView: TFrGridReadView;
  VColumn: TFrGridColumnInfo;
  VEvent: TFrViewEvent;
  VLine: string;
begin
  for VView in pPlan.Form.Views do
  begin
    Writeln(Format('view %s (%s) dataset %s -> %s: %d columns', [VView.ViewName, FrViewClassName(VView.ViewClass),
      if VView.Dataset = '' then '(none)' else VView.Dataset, if VView.TableName = '' then '(no table)' else VView.TableName,
      Length(VView.Columns)]));
    for VColumn in VView.Columns do
      Writeln(Format('  [%d] %s field %s%s', [VColumn.Column.ColumnIndex, VColumn.Column.ColumnName,
        if VColumn.Column.FieldName = '' then '(none)' else VColumn.Column.FieldName,
        if VColumn.IsUnbound then ' (unbound ' + FrUnboundKindName(VColumn.UnboundKind) + ')' else '']));
    for VEvent in pPlan.Form.ViewEvents do
      if SameText(VEvent.ViewName, VView.ViewName) then
        Writeln(Format('  view event %s: %d lines', [VEvent.Event, Length(VEvent.Code.Split([#10]))]));
  end;
  Writeln('# plan ', pPlan.PlanId);
  for VLine in RenderChangeSetText(pPlan.ChangeSet) do
    Writeln(VLine);
  for VLine in pPlan.Warnings do
    Writeln('warning: ', VLine);
  if pOptions.Write then
  begin
    Writeln('applied: ', pApplied, ' changes');
    if pBackup <> '' then
      Writeln('backup ', pBackup);
  end
  else
    Writeln(DRY_RUN_LINE);
end;

function RunOptions(const pPath: string; const pOptions: TRunOptions): Integer;
var
  VRepo: TFDConnection;
  VDfm, VBackup: string;
  VForm: TFrGridReadForm;
  VTables: TArray<TFrDatasetTable>;
  VColumnEvents: TArray<TFrLayoutEventChange>;
  VCaptions: TArray<TFrFieldCaptionChange>;
  VPlan: TFrGridReadPlan;
  VChosen: TArray<TFrChange>;
  VApplied: Integer;
begin
  if not TFile.Exists(pPath) then
    raise EFrGridReadError.Create('the repository does not exist (run repo init first): ' + pPath);
  VDfm := ExpandFileName(pOptions.DfmFile);
  if not TFile.Exists(VDfm) then
    raise EFrGridReadError.Create('the DFM does not exist: ' + VDfm);
  VForm := ReadGridForm(TSourceFile.ReadAllBytes(VDfm), VDfm, pOptions.ViewName);
  if (pOptions.UnitFile <> '') and not TFile.Exists(pOptions.UnitFile) then
    raise EFrGridReadError.Create('the unit does not exist: ' + pOptions.UnitFile);
  ReadViewEventCode(VForm, if pOptions.UnitFile <> '' then ExpandFileName(pOptions.UnitFile) else ChangeFileExt(VDfm, '.pas'));
  VApplied := 0;
  VBackup := '';
  VRepo := OpenRepository(pPath, not pOptions.Write);
  try
    VTables := GridDatasetTables(VRepo, VDfm, VForm.Warnings, VColumnEvents, VCaptions);
    VPlan := PlanGridRead(VRepo, VForm, VTables, VColumnEvents, VCaptions);
    if pOptions.Write then
    begin
      VChosen := ChosenChanges(VPlan, pOptions.SelectFile);
      if Length(VChosen) > 0 then
      begin
        VBackup := BackupRepository(pPath);
        VApplied := ApplyGridRead(VRepo, VPlan, VChosen);
      end;
    end;
  finally
    VRepo.Free;
  end;
  if pOptions.Json then
    PrintJson(VPlan, pOptions, VApplied, VBackup)
  else
    PrintText(VPlan, pOptions, VApplied, VBackup);
  Result := EXIT_OK;
end;

function RunRepoGridReadVerb(const pSub, pPath: string; pJson: Boolean): Integer;
var
  VOptions: TRunOptions;
  VError: string;
begin
  VOptions := ReadOptions(pJson, VError);
  if VError <> '' then
  begin
    Writeln(ErrOutput, 'repo ', pSub, ': ', VError);
    Exit(EXIT_USAGE);
  end;
  try
    Result := RunOptions(pPath, VOptions);
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, 'repo ', pSub, ': ', E.Message);
      Result := if E is EFrChangeSetError then EXIT_USAGE else EXIT_FAIL;
    end;
  end;
end;

end.
