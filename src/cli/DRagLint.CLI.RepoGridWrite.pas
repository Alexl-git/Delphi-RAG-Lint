unit DRagLint.CLI.RepoGridWrite;

{ drag-lint 1.60 -- lane FR-WRITE: `repo write-grid`, columns for the data, calculated and lookup fields and the
  unbound (graphic / text) entries of a repository table into a TcxGridDBTableView or TDBGrid of a form (1.61
  FR2-VIEWS-W: also a TcxGridDBBandedTableView or TcxGridDBLayoutView, with the placement and the bands / groups the
  repository holds; a schema-6 repository is refused for those; 1.63 FR3-WRITE: also an FDGridProvider
  TFDGPGridTableView, whose handler macros are expanded in the provider dialect) (PLAN-160
  item 6; owner defaults Q160-3 A, Q160-5 A: only missing columns are added, nothing is changed or deleted; Q160-6 A).
  DRagLint.CLI.Repo resolves the repository path and dispatches here in ONE line; the flags are read from the command
  line (ParseArgs already accepts every flag: --dfm, --unit, --to, --table, --select, --apply, --dry-run, --json).
  Planner and writer: DRagLint.FieldRepo.GridWrite. Contract: C:\TEMP\claude\lanes\v160\CONTRACTS.md section 5. }

interface

const
  /// <summary>This unit's part of the `repo` sub-verb list in the "use one of" message.</summary>
  /// <remarks>Starts with ', '.</remarks>
  REPO_GRIDWRITE_SUBS = ', write-grid';

/// <summary>True for the sub-verb this unit runs: write-grid.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True when RunRepoGridWriteVerb handles it.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.DispatchRepo (DRagLint.CLI.Repo.pas), DRagLint.CLI.Repo.IsGridLaneSub (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: SameText(pSub, SUB_WRITE_GRID)</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsRepoGridWriteSub(const pSub: string): Boolean;

/// <summary>Runs `repo write-grid --dfm FILE [--unit FILE] --to VIEW [--table TABLE] [--apply | --select FILE]
/// [--columns NAMES] [--dry-run] [--json]`.</summary>
/// <param name="pSub">The sub-verb, for messages.</param>
/// <param name="pPath">The repository file (already resolved from --repo / --project); opened read-only.</param>
/// <param name="pJson">--json: one JSON object (CONTRACTS.md section 5: verb, mode, plan, form, dfm, view, class,
/// table, columns, changeSet, notes, remarks, applied, written, backups) instead of text. 1.61: every column also has
/// container, rowIndex, colIndex, layout; `containers` lists the bands and layout groups the plan adds.</param>
/// <returns>0 = ok (a dry run and a plan without changes included); 1 = a form or unit that cannot be read, a view
/// the form does not have or that is no TcxGridDBTableView / TcxGridDBBandedTableView / TcxGridDBLayoutView /
/// TFDGPGridTableView / TDBGrid, a repository that does not exist or is below
/// schema 6, a plan the --select file does not belong to, a file that cannot be written; 2 = a usage error: no --dfm,
/// no --to, no table (no --table, the view's dataset names none, the repository holds no column of the view and
/// read-dfm resolves none), a --select file that does not exist, has no
/// `# plan ID` line or names an unknown or blocked id (nothing is written).</returns>
/// <remarks>
/// --unit defaults to the .pas beside the DFM. --table defaults to the table of the view's dataset
/// (UpdateOptions.UpdateTableName / UpdateTableName / TableName; 1.63: the TABLE= part of a TFDGPGridTableView's
/// DescribeKey), else the TABLE_NAME of the repository's
/// DL_GRID_COLUMNS rows of the view, else (1.67 TT-2) what `repo read-dfm` resolves for the view's dataset on this
/// form (DRagLint.CLI.RepoGridRead.GridDatasetTables: the one table of its SQL, a CopyDataSet / AttachedTo link, or
/// on a schema-9 repository the dataset home `@Form.Dataset` of a dataset with no table, whose fields of every kind
/// are then offered). The default is a DRY RUN: no file changes. --apply writes every change that is
/// not blocked, --select exactly the ids its file names (one id per line, or `all`; the file must hold the `# plan ID`
/// line of the dry run); --dry-run wins over both. Every changed file (.dfm, .pas) gets a backup beside it. Not
/// thread-safe; reads ParamStr.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.DispatchRepo (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: DRagLint.CLI.RepoGridWrite.ReadOptions, DRagLint.CLI.RepoGridWrite.RunOptions, Writeln</para>
/// <para>Returns: EXIT_USAGE; RunOptions(pPath, VOptions); if (E is EFrChangeSetError) or (E is EGridWriteUsage) or (E is EGridWriteSelectError) then EXIT_USAGE</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DRagLint.CLI.RepoGridWrite.ReadOptions"/>
/// <seealso cref="DRagLint.CLI.RepoGridWrite.RunOptions"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRepoGridWriteVerb(const pSub, pPath: string; pJson: Boolean): Integer;

implementation

uses
  DRagLint.Core.CmdArgs, DRagLint.Core.Encoding, { TSourceFile }
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.ChangeSet,
  DRagLint.FieldRepo.DfmWrite,
  DRagLint.FieldRepo.GridCopy,
  DRagLint.FieldRepo.GridModel,
  DRagLint.FieldRepo.GridRead,
  DRagLint.FieldRepo.GridReadPlan,
  DRagLint.FieldRepo.GridWrite,
  DRagLint.FieldRepo.FieldMarks,
  DRagLint.FieldRepo.Schema,
  DRagLint.CLI.RepoGridRead;

const
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  SUB_WRITE_GRID = 'write-grid';
  PLAN_MARK = '# plan ';
  DRY_RUN_LINE = 'dry run: nothing written (add --apply, or --select <file> with the # plan line and the ids, to write)';

type
  { A usage error found after the flags were read (no table): exit 2. }
  EGridWriteUsage = class(Exception);

  TRunOptions = record
    DfmFile: string;
    UnitFile: string;
    View: string;
    Table: string;
    SelectFile: string;
    Columns: TArray<string>;
    Write: Boolean;
    Json: Boolean;
  end;

function IsRepoGridWriteSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_WRITE_GRID);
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
  Result.View := CommandLineValue('--to');
  Result.Table := CommandLineValue('--table');
  Result.SelectFile := CommandLineValue('--select');
  if CommandLineValue('--columns') <> '' then
    Result.Columns := CommandLineValue('--columns').Split([',']);
  Result.Write := (CommandLineFlag('--apply') or (Result.SelectFile <> '')) and not CommandLineFlag('--dry-run');
  if Result.DfmFile = '' then
    pError := 'give the form: --dfm <file.dfm>'
  else if Result.View = '' then
    pError := 'give the grid view (TcxGridDBTableView, TcxGridDBBandedTableView, TcxGridDBLayoutView, TFDGPGridTableView or TDBGrid) to write into: --to <view>'
  else if (Result.SelectFile <> '') and not TFile.Exists(Result.SelectFile) then
    pError := 'the --select file does not exist: ' + Result.SelectFile;
end;

function LoadForm(const pOptions: TRunOptions): TGridCopyForm;
var
  VUnit: string;
begin
  if not TFile.Exists(pOptions.DfmFile) then
    raise EGridWriteError.Create('the DFM does not exist: ' + pOptions.DfmFile);
  Result := Default(TGridCopyForm);
  Result.DfmFile := ExpandFileName(pOptions.DfmFile);
  Result.DfmBytes := TSourceFile.ReadAllBytes(Result.DfmFile);
  VUnit := if pOptions.UnitFile <> '' then ExpandFileName(pOptions.UnitFile) else ChangeFileExt(Result.DfmFile, '.pas');
  if TFile.Exists(VUnit) then
  begin
    Result.UnitFile := VUnit;
    Result.UnitBytes := TSourceFile.ReadAllBytes(VUnit);
  end
  else if pOptions.UnitFile <> '' then
    raise EGridWriteError.Create('the unit does not exist: ' + pOptions.UnitFile);
end;

{ 1.67 TT-2: read-dfm's resolver names the table of the view's dataset -- a query with SQL only, a CopyDataSet /
  AttachedTo link, or (schema 9) the dataset home of a dataset with no table. '' = none (no dataset on this form, or
  unresolved). }
function ResolvedTable(pConn: TFDConnection; const pForm: TGridCopyForm; const pView: string): string;
var
  VViews: TArray<TFrGridReadView>;
  VWarnings: TArray<string>;
begin
  VViews := ReadGridForm(pForm.DfmBytes, pForm.DfmFile, pView).Views;
  if (Length(VViews) = 0) or (VViews[0].Dataset = '') then
    Exit('');
  VWarnings := nil;
  Result := GridTableOfDataset(GridDatasetTables(pConn, pForm.DfmFile, VWarnings), VViews[0].Dataset);
end;

{ --header-hints (2.15): the long labels of the table as HeaderHint of the columns. }
procedure AddHeaderHints(pConn: TFDConnection; const pPath: string; pClass: TFrGridViewClass; var pRequest: TGridWriteRequest);
var
  VMark: TFieldMark;
  VI: Integer;
begin
  if not (pClass in [fgvCxGridDBTableView, fgvCxGridDBBandedTableView]) then
    raise EGridWriteUsage.Create('--header-hints is for the columns of a cxGrid table view or banded view: ' + pRequest.View + ' has no HeaderHint');
  if FieldMarkSchemaNote(pConn, pPath) <> '' then
    raise EGridWriteError.Create(FieldMarkSchemaNote(pConn, pPath));
  for VMark in LoadFieldMarks(pConn, fmLongLabel, pRequest.TableName) do
    for VI := 0 to High(pRequest.Rows) do
      if SameText(pRequest.Rows[VI].FieldName, VMark.FieldName) then
        pRequest.Rows[VI].HeaderHint := VMark.LongLabel;
end;

{ The table and the rows the repository offers for the view. }
function LoadRequest(const pPath: string; const pForm: TGridCopyForm; const pOptions: TRunOptions): TGridWriteRequest;
var
  VConn: TFDConnection;
  VFormName: string;
  VStored: TArray<TFrGridColumnInfo>;
  VClass: TFrGridViewClass;
begin
  Result := Default(TGridWriteRequest);
  Result.View := pOptions.View;
  Result.Columns := pOptions.Columns;
  VClass := PlanGridWrite(pForm, Result).ViewClass; // no rows: refuses a view the form does not have before the table is asked for
  Result.TableName := GridWriteTableOf(pForm, pOptions.View, VFormName);
  if pOptions.Table <> '' then
    Result.TableName := pOptions.Table;
  if not TFile.Exists(pPath) then
    raise EGridWriteError.Create('the repository does not exist: ' + pPath);
  VConn := OpenRepository(pPath, True);
  try
    if Result.TableName = '' then
    begin
      VStored := LoadGridColumns(VConn, VFormName, pOptions.View);
      if Length(VStored) > 0 then
        Result.TableName := VStored[0].Column.TableName;
    end;
    if Result.TableName = '' then
      Result.TableName := ResolvedTable(VConn, pForm, pOptions.View);
    if Result.TableName = '' then
      raise EGridWriteUsage.Create('the table of ' + pOptions.View
        + ' is not known (its dataset names none, read-dfm resolves none and the repository holds no column of it): '
        + 'give --table <TABLE>');
    Result.Rows := LoadGridWriteRows(VConn, VFormName, pOptions.View, Result.TableName);
    if CommandLineFlag('--header-hints') then
      AddHeaderHints(VConn, pPath, VClass, Result);
    if VClass in [fgvCxGridDBBandedTableView, fgvCxGridDBLayoutView] then
      Result.Containers := LoadGridWriteContainers(VConn, VFormName, pOptions.View); // schema 6: refused here
  finally
    VConn.Free;
  end;
end;

{ Ids say nothing without the plan they were read from. }
function ChosenIds(const pPlan: TGridWritePlan; const pSelectFile: string): TArray<Integer>;
var
  VLines: TArray<string>;
  VLine: string;
begin
  if pSelectFile = '' then
    Exit(GridWriteDefaultIds(pPlan));
  VLines := TSourceFile.ReadAllLines(pSelectFile);
  for VLine in VLines do
    if Trim(VLine).StartsWith(PLAN_MARK, True) then
      Exit(SelectGridWrite(pPlan, VLines));
  raise EFrChangeSetError.Create('the --select file has no line ' + QuotedStr(PLAN_MARK + '<id>') +
    ': copy it from the dry run the ids are from. Nothing written');
end;

procedure PrintResult(const pPlan: TGridWritePlan; const pOptions: TRunOptions; pApplied: Integer;
  const pOutputs: TArray<TDfmwOutput>; const pBackups: TArray<string>);
var
  VLine, VBackup: string;
  VRoot: TJSONObject;
  VBackupList: TJSONArray;
  VOutput: TDfmwOutput;
begin
  if not pOptions.Json then
  begin
    for VLine in RenderGridWriteText(pPlan) do
      Writeln(VLine);
    if pOptions.Write then
    begin
      Writeln('applied ', pApplied, ', written ', Length(pOutputs));
      for VOutput in pOutputs do
        Writeln('written ', VOutput.FileName);
      for VBackup in pBackups do
        Writeln('backup ', VBackup);
    end
    else
      Writeln(DRY_RUN_LINE);
    Exit;
  end;
  VRoot := TJSONObject.ParseJSONValue(RenderGridWriteJson(pPlan)) as TJSONObject;
  try
    VRoot.AddPair('mode', if not pOptions.Write then 'dry-run' else if pOptions.SelectFile <> '' then 'select' else 'apply');
    VRoot.AddPair('applied', TJSONNumber.Create(pApplied));
    VRoot.AddPair('written', TJSONBool.Create(Length(pOutputs) > 0));
    VBackupList := TJSONArray.Create;
    VRoot.AddPair('backups', VBackupList);
    for VBackup in pBackups do
      VBackupList.Add(VBackup);
    Writeln(VRoot.ToJSON);
  finally
    VRoot.Free;
  end;
end;

function RunOptions(const pPath: string; const pOptions: TRunOptions): Integer;
var
  VForm: TGridCopyForm;
  VPlan: TGridWritePlan;
  VIds: TArray<Integer>;
  VOutputs: TArray<TDfmwOutput>;
  VBackups: TArray<string>;
begin
  VForm := LoadForm(pOptions);
  VPlan := PlanGridWrite(VForm, LoadRequest(pPath, VForm, pOptions));
  VIds := nil;
  VOutputs := nil;
  VBackups := nil;
  if pOptions.Write then
  begin
    VIds := ChosenIds(VPlan, pOptions.SelectFile);
    VOutputs := ApplyGridWrite(VPlan, VIds);
    VBackups := WriteOutputs(VOutputs);
  end;
  PrintResult(VPlan, pOptions, Length(VIds), VOutputs, VBackups);
  Result := EXIT_OK;
end;

function RunRepoGridWriteVerb(const pSub, pPath: string; pJson: Boolean): Integer;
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
      Result := if (E is EFrChangeSetError) or (E is EGridWriteUsage) or (E is EGridWriteSelectError) then EXIT_USAGE else EXIT_FAIL;
    end;
  end;
end;

end.
