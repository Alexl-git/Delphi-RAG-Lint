unit DRagLint.CLI.RepoEventGen;

{ drag-lint 1.61 -- lane FR2-EVENTS: `repo gen-events`, the stored code of grid column events (OnGetDisplayText,
  OnCustomDrawCell, OnGetDataText, OnGetProperties, OnGetCellHint) into NEW handlers of a form whose view lacks them
  (PLAN-161 row 5, INBOX R5; add only: an assigned event is reported, never replaced). DRagLint.CLI.Repo resolves the
  repository path and dispatches here in ONE line; the flags are read from the command line (ParseArgs already accepts
  every flag: --dfm, --unit, --to, --table, --select, --apply, --dry-run, --json). Planner and writer:
  DRagLint.FieldRepo.EventGen. Contract: C:\TEMP\claude\lanes\v161\CONTRACTS-161.md section 5. }

interface

uses
  System.SysUtils;

const
  /// <summary>This unit's part of the `repo` sub-verb list in the "use one of" message.</summary>
  /// <remarks>Starts with ', '.</remarks>
  REPO_EVENTGEN_SUBS = ', gen-events';

/// <summary>True for the sub-verb this unit runs: gen-events.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True when RunRepoEventGenVerb handles it.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.DispatchRepo (DRagLint.CLI.Repo.pas), DRagLint.CLI.Repo.IsGridLaneSub (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: SameText(pSub, SUB_NAME)</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsRepoEventGenSub(const pSub: string): Boolean;

/// <summary>Runs `repo gen-events --dfm FILE [--unit FILE] --to VIEW [--table TABLE] [--apply | --select FILE]
/// [--dry-run] [--json]`.</summary>
/// <param name="pSub">The sub-verb, for messages.</param>
/// <param name="pPath">The repository file (already resolved from --repo / --project); opened read-only.</param>
/// <param name="pJson">--json: one JSON object (verb, mode, plan, form, dfm, unit, view, class, layout, table,
/// handlers, changeSet, notes, remarks, applied, written, backups) instead of text.</param>
/// <param name="pUnitsOf">Asked for the units that declare a name the code uses (2.20); nil = nobody knows.</param>
/// <returns>0 = ok (a dry run and a plan without changes included); 1 = a form or unit that cannot be read, a view the
/// form does not have or that is no TcxGridDBTableView / TcxGridDBBandedTableView / TcxGridDBLayoutView, a repository
/// that does not exist or is below schema 3, a plan the --select file does not belong to, a file that cannot be
/// written; 2 = a usage error: no --dfm, no --to, no table (no --table and the view's dataset names none), a --select
/// file that does not exist, has no `# plan ID` line or names an unknown or blocked id (nothing is written).</returns>
/// <remarks>
/// --unit defaults to the .pas beside the DFM. --table defaults to the table of the view's dataset
/// (UpdateOptions.UpdateTableName / UpdateTableName / TableName). The layout type (DBTable / DBBanded / DBLayout) follows
/// the view's class. The default is a DRY RUN: no file changes. --apply writes every change that is not blocked,
/// --select exactly the ids its file names (one id per line, or `all`; the file must hold the `# plan ID` line of the
/// dry run); --dry-run wins over both. Every changed file (.dfm, .pas) gets a backup beside it. Not thread-safe; reads
/// ParamStr.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.DispatchRepo (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: DRagLint.CLI.RepoEventGen.ReadOptions, DRagLint.CLI.RepoEventGen.RunOptions, Writeln</para>
/// <para>Returns: EXIT_USAGE; RunOptions(pPath, VOptions); if (E is EFrChangeSetError) or (E is EEventGenUsage) then EXIT_USAGE</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DRagLint.CLI.RepoEventGen.ReadOptions"/>
/// <seealso cref="DRagLint.CLI.RepoEventGen.RunOptions"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRepoEventGenVerb(const pSub, pPath: string; pJson: Boolean; const pUnitsOf: TFunc<string, string>): Integer;

implementation

uses
  DRagLint.Core.CmdArgs, DRagLint.Core.Encoding, { TSourceFile }
  System.Math,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.ChangeSet,
  DRagLint.FieldRepo.DfmRead,
  DRagLint.FieldRepo.DfmReadInherit,
  DRagLint.FieldRepo.DfmWrite,
  DRagLint.FieldRepo.GridCopy,
  DRagLint.FieldRepo.EventGen,
  DRagLint.FieldRepo.GridViewEvents,
  DRagLint.FieldRepo.Schema;

const
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  SUB_NAME = 'gen-events';
  OBJECT_WORD = 'object';       // how a text DFM starts
  INHERITED_WORD = 'inherited';
  PLAN_MARK = '# plan ';
  FROM_PARTS = 2; // FORM.VIEW
  CHAIN_LEVELS = 32; // ancestor forms followed; more is a cycle
  DRY_RUN_LINE = 'dry run: nothing written (add --apply, or --select <file> with the # plan line and the ids, to write)';

type
  { A usage error found after the flags were read (no table): exit 2. }
  EEventGenUsage = class(Exception);

  TRunOptions = record
    DfmFile: string;
    UnitFile: string;
    View: string;
    FromForm: string;
    FromView: string;
    Table: string;
    SelectFile: string;
    Write: Boolean;
    Json: Boolean;
  end;

function IsRepoEventGenSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_NAME);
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
var
  VFrom: TArray<string>;
begin
  pError := '';
  Result := Default(TRunOptions);
  Result.Json := pJson;
  Result.DfmFile := CommandLineValue('--dfm');
  Result.UnitFile := CommandLineValue('--unit');
  Result.View := CommandLineValue('--to');
  VFrom := CommandLineValue('--from').Split(['.']);
  if Length(VFrom) = FROM_PARTS then
  begin
    Result.FromForm := VFrom[0];
    Result.FromView := VFrom[1];
  end;
  Result.Table := CommandLineValue('--table');
  Result.SelectFile := CommandLineValue('--select');
  Result.Write := (CommandLineFlag('--apply') or (Result.SelectFile <> '')) and not CommandLineFlag('--dry-run');
  if Result.DfmFile = '' then
    pError := 'give the form: --dfm <file.dfm>'
  else if Result.View = '' then
    pError := 'give the grid view whose columns get the handlers: --to <view>'
  else if (VFrom <> nil) and ((Result.FromForm = '') or (Result.FromView = '')) then
    pError := '--from names the form and view whose stored view events are written: --from <FORM>.<VIEW>'
  else if (Result.SelectFile <> '') and not TFile.Exists(Result.SelectFile) then
    pError := 'the --select file does not exist: ' + Result.SelectFile;
end;

{ 1.69.1: the text DFMs of the ancestor forms, nearest first (found as repo read-dfm finds them); up to the first that is not
  found or is binary. }
function AncestorDfms(const pDfmFile: string): TArray<TBytes>;
var
  VAncestry: IDfmrAncestry;
  VFile: string;
  VBytes: TBytes;
  VKind: string;
begin
  Result := nil;
  VAncestry := NewDfmrAncestry(LoadDfmForm, NewDfmrModuleFinder);
  VFile := VAncestry.AncestorFile(pDfmFile);
  while (VFile <> '') and (Length(Result) < CHAIN_LEVELS) do
  begin
    VBytes := TSourceFile.ReadAllBytes(VFile);
    VKind := TSourcePage.ByteText(VBytes, 0, Min(Length(VBytes), Length(INHERITED_WORD)));
    if not (StartsText(OBJECT_WORD, VKind) or SameText(VKind, INHERITED_WORD)) then
      Exit;
    Result := Result + [VBytes];
    VFile := VAncestry.AncestorFile(VFile);
  end;
end;

function LoadForm(const pOptions: TRunOptions): TGridCopyForm;
var
  VUnit: string;
begin
  if not TFile.Exists(pOptions.DfmFile) then
    raise EEventGenError.Create('the DFM does not exist: ' + pOptions.DfmFile);
  Result := Default(TGridCopyForm);
  Result.DfmFile := ExpandFileName(pOptions.DfmFile);
  Result.DfmBytes := TSourceFile.ReadAllBytes(Result.DfmFile);
  Result.AncestorDfms := AncestorDfms(Result.DfmFile);
  VUnit := if pOptions.UnitFile <> '' then ExpandFileName(pOptions.UnitFile) else ChangeFileExt(Result.DfmFile, '.pas');
  if TFile.Exists(VUnit) then
  begin
    Result.UnitFile := VUnit;
    Result.UnitBytes := TSourceFile.ReadAllBytes(VUnit);
  end
  else if pOptions.UnitFile <> '' then
    raise EEventGenError.Create('the unit does not exist: ' + pOptions.UnitFile);
end;

{ 1.69: the stored events of the view (of --from when given: an error when the repository has none), and the other views of the
  table that have some. }
procedure LoadViewEventRows(pConn: TFDConnection; const pFormName: string; const pOptions: TRunOptions;
  var pRequest: TEventGenRequest);
var
  VEvent: TFrViewEvent;
  VName: string;
begin
  if pOptions.FromForm <> '' then
  begin
    pRequest.ViewEvents := LoadViewEvents(pConn, pOptions.FromForm, pOptions.FromView);
    if Length(pRequest.ViewEvents) = 0 then
      raise EEventGenError.Create('the repository holds no view events of ' + pOptions.FromForm + '.' + pOptions.FromView
        + ' (repo read-grid --apply on that form stores them)');
    Exit;
  end;
  pRequest.ViewEvents := LoadViewEvents(pConn, pFormName, pOptions.View);
  for VEvent in LoadViewEvents(pConn, '', '') do
  begin
    VName := VEvent.FormName + '.' + VEvent.ViewName;
    if (pRequest.TableName <> '') and SameText(VEvent.TableName, pRequest.TableName)
      and not MatchText(VName, pRequest.OtherViews) and not SameText(VName, pFormName + '.' + pOptions.View) then
      pRequest.OtherViews := pRequest.OtherViews + [VName];
  end;
end;

{ The table, the layout and the stored bodies the repository offers for the view. }
function LoadRequest(const pPath: string; const pForm: TGridCopyForm; const pOptions: TRunOptions): TEventGenRequest;
var
  VConn: TFDConnection;
  VFormName, VLayout: string;
begin
  Result := Default(TEventGenRequest);
  Result.View := pOptions.View;
  Result.TableName := EventGenTableOf(pForm, pOptions.View, VFormName, VLayout);
  if pOptions.Table <> '' then
    Result.TableName := pOptions.Table;
  if not TFile.Exists(pPath) then
    raise EEventGenError.Create('the repository does not exist: ' + pPath);
  VConn := OpenRepository(pPath, True);
  try
    LoadViewEventRows(VConn, VFormName, pOptions, Result);
    { view events need no table }
    if (Result.TableName = '') and (Length(Result.ViewEvents) = 0) then
      raise EEventGenUsage.Create('the table of ' + pOptions.View + ' is not known (its dataset names none): give --table <TABLE>');
    if Result.TableName <> '' then
    begin
      Result.Rows := LoadEventGenRows(VConn, Result.TableName, VLayout);
      Result.Fields := LoadEventGenFields(VConn, Result.TableName);
    end;
  finally
    VConn.Free;
  end;
end;

{ Ids say nothing without the plan they were read from. }
function ChosenIds(const pPlan: TEventGenPlan; const pSelectFile: string): TArray<Integer>;
var
  VLines: TArray<string>;
  VLine: string;
begin
  if pSelectFile = '' then
    Exit(EventGenDefaultIds(pPlan));
  VLines := TSourceFile.ReadAllLines(pSelectFile);
  for VLine in VLines do
    if Trim(VLine).StartsWith(PLAN_MARK, True) then
      Exit(SelectEventGen(pPlan, VLines));
  raise EFrChangeSetError.Create('the --select file has no line ' + QuotedStr(PLAN_MARK + '<id>') +
    ': copy it from the dry run the ids are from. Nothing written');
end;

procedure PrintResult(const pPlan: TEventGenPlan; const pOptions: TRunOptions; pApplied: Integer;
  const pOutputs: TArray<TDfmwOutput>; const pBackups: TArray<string>);
var
  VLine, VBackup: string;
  VRoot: TJSONObject;
  VBackupList: TJSONArray;
  VOutput: TDfmwOutput;
begin
  if not pOptions.Json then
  begin
    for VLine in RenderEventGenText(pPlan) do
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
  VRoot := TJSONObject.ParseJSONValue(RenderEventGenJson(pPlan)) as TJSONObject;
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

function RunOptions(const pPath: string; const pOptions: TRunOptions; const pUnitsOf: TFunc<string, string>): Integer;
var
  VRequest: TEventGenRequest;
  VForm: TGridCopyForm;
  VPlan: TEventGenPlan;
  VIds: TArray<Integer>;
  VOutputs: TArray<TDfmwOutput>;
  VBackups: TArray<string>;
begin
  VForm := LoadForm(pOptions);
  VRequest := LoadRequest(pPath, VForm, pOptions);
  VRequest.UnitsOf := pUnitsOf;
  VPlan := PlanEventGen(VForm, VRequest);
  VIds := nil;
  VOutputs := nil;
  VBackups := nil;
  if pOptions.Write then
  begin
    VIds := ChosenIds(VPlan, pOptions.SelectFile);
    VOutputs := ApplyEventGen(VPlan, VIds);
    VBackups := WriteOutputs(VOutputs);
  end;
  PrintResult(VPlan, pOptions, Length(VIds), VOutputs, VBackups);
  Result := EXIT_OK;
end;

function RunRepoEventGenVerb(const pSub, pPath: string; pJson: Boolean; const pUnitsOf: TFunc<string, string>): Integer;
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
    Result := RunOptions(pPath, VOptions, pUnitsOf);
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, 'repo ', pSub, ': ', E.Message);
      Result := if (E is EFrChangeSetError) or (E is EEventGenUsage) then EXIT_USAGE else EXIT_FAIL;
    end;
  end;
end;

end.
