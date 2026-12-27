unit DRagLint.CLI.RepoCalcGen;

{ drag-lint 1.61 -- lane FR2-CALC: `repo gen-calc` (PLAN-161 row 4; contract CONTRACTS-161.md section 4). DRagLint.CLI.Repo
  resolves the repository path and dispatches here in ONE line; the flags are read from the command line (ParseArgs
  already accepts every flag). Generator: DRagLint.FieldRepo.CalcGen. }

interface

const
  /// <summary>This unit's part of the `repo` sub-verb list in the "use one of" message.</summary>
  /// <remarks>Starts with ', '.</remarks>
  REPO_CALCGEN_SUBS = ', gen-calc';

/// <summary>True for the sub-verb this unit runs: gen-calc.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True when RunRepoCalcGenVerb handles it.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.DispatchRepo (DRagLint.CLI.Repo.pas), DRagLint.CLI.Repo.IsGridLaneSub (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: SameText(pSub, SUB_NAME)</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsRepoCalcGenSub(const pSub: string): Boolean;

/// <summary>Runs `repo gen-calc --dfm FILE [--unit FILE] [--dataset NAME] [--apply | --select FILE] [--dry-run] [--json]`:
/// the calc / internal-calc bodies of the repository, macros expanded and in dependency order, into ONE volatile region
/// per dataset in the OnCalcFields handler the DFM names.</summary>
/// <param name="pSub">The sub-verb, for messages.</param>
/// <param name="pPath">The repository file (already resolved from --repo / --project); opened read-only.</param>
/// <param name="pJson">--json: the JSON of RenderCalcGenJson plus mode (dry-run / apply / select), applied, written,
/// backups, instead of text.</param>
/// <returns>0 = ok (a dry run and a plan without changes included); 1 = a refused region (a calc cycle, a shared or
/// missing handler, a hand-edited hashed region ...), a form or unit that cannot be read, a repository that does not
/// exist, a --select of another plan, a file that cannot be written; 2 = a usage error: no --dfm, a --select file that
/// does not exist, has no `# plan ID` line or names an unknown id (nothing is written).</returns>
/// <remarks>
/// The default is a DRY RUN. --apply writes every change, --select exactly the ids its file names; --dry-run
/// wins over both. A refused region does not stop the others from being written. The changed unit gets a backup beside
/// it (it keeps what a volatile region held). Not thread-safe; reads ParamStr.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.DispatchRepo (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: DRagLint.CLI.RepoCalcGen.ReadOptions, DRagLint.CLI.RepoCalcGen.RunOptions, Writeln</para>
/// <para>Returns: EXIT_USAGE; RunOptions(pPath, VOptions); if (E is EFrChangeSetError) or (E is ECalcGenUsage) then EXIT_USAGE</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DRagLint.CLI.RepoCalcGen.ReadOptions"/>
/// <seealso cref="DRagLint.CLI.RepoCalcGen.RunOptions"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRepoCalcGenVerb(const pSub, pPath: string; pJson: Boolean): Integer;

implementation

uses
  DRagLint.Core.CmdArgs, DRagLint.Core.OutputEncoding, DRagLint.Core.Encoding, { TSourceFile }
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.ChangeSet,
  DRagLint.FieldRepo.DfmWrite,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.CalcGen;

const
  SUB_NAME = 'gen-calc';
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  PLAN_MARK = '# plan ';
  DRY_RUN_LINE = 'dry run: nothing written (add --apply, or --select <file> with the # plan line and the ids, to write)';

type
  { A usage error found after the flags were read: exit 2. }
  ECalcGenUsage = class(Exception);

  TRunOptions = record
    DfmFile: string;
    UnitFile: string;
    Dataset: string;
    SelectFile: string;
    Write: Boolean;
    Json: Boolean;
  end;

  { What a run wrote. }
  TRunResult = record
    Applied: Integer;
    Written: Boolean;
    Backups: TArray<string>;
  end;

function IsRepoCalcGenSub(const pSub: string): Boolean;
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
begin
  pError := '';
  Result := Default(TRunOptions);
  Result.Json := pJson;
  Result.DfmFile := CommandLineValue('--dfm');
  Result.UnitFile := CommandLineValue('--unit');
  Result.Dataset := CommandLineValue('--dataset');
  Result.SelectFile := CommandLineValue('--select');
  Result.Write := (CommandLineFlag('--apply') or (Result.SelectFile <> '')) and not CommandLineFlag('--dry-run');
  if Result.DfmFile = '' then
    pError := 'give the form: --dfm <file.dfm>'
  else if (Result.SelectFile <> '') and not TFile.Exists(Result.SelectFile) then
    pError := 'the --select file does not exist: ' + Result.SelectFile;
end;

{ Ids say nothing without the plan they were read from. }
function ChosenIds(const pPlan: TCalcGenPlan; const pSelectFile: string): TArray<Integer>;
var
  VLines: TArray<string>;
  VLine: string;
begin
  if pSelectFile = '' then
    Exit(CalcGenDefaultIds(pPlan));
  VLines := TSourceFile.ReadAllLines(pSelectFile);
  for VLine in VLines do
    if Trim(VLine).StartsWith(PLAN_MARK, True) then
      Exit(SelectCalcGen(pPlan, VLines));
  raise ECalcGenUsage.Create('the --select file has no line ' + QuotedStr(PLAN_MARK + '<id>') +
    ': copy it from the dry run the ids are from. Nothing written');
end;

function WriteUnit(pRepo: TFDConnection; const pPlan: TCalcGenPlan; const pOptions: TRunOptions): TRunResult;
var
  VIds: TArray<Integer>;
  VOutput: TDfmwOutput;
  VText: string;
begin
  Result := Default(TRunResult);
  VIds := ChosenIds(pPlan, pOptions.SelectFile);
  Result.Applied := Length(VIds);
  VText := CalcGenTextFor(pRepo, pPlan, VIds);
  if VText = pPlan.Plan.OldText then
    Exit;
  if HasWideCharacter(VText) then
    raise ECalcGenUsage.Create('the new text holds a character above 127 (a name in the form); gen-calc writes 7-bit ASCII only. Nothing written');
  VOutput.FileName := pPlan.Plan.FileName;
  VOutput.OldBytes := TEncoding.ASCII.GetBytes(pPlan.Plan.OldText);
  VOutput.NewBytes := TEncoding.ASCII.GetBytes(VText);
  Result.Backups := WriteOutputs([VOutput]);
  Result.Written := True;
end;

procedure PrintResult(const pPlan: TCalcGenPlan; const pOptions: TRunOptions; const pRun: TRunResult);
var
  VLine, VBackup: string;
  VRoot: TJSONObject;
  VBackups: TJSONArray;
begin
  if not pOptions.Json then
  begin
    for VLine in RenderCalcGenText(pPlan) do
      Writeln(VLine);
    if not pOptions.Write then
      Writeln(DRY_RUN_LINE)
    else
    begin
      Writeln('applied ', pRun.Applied, ', written ', if pRun.Written then 1 else 0);
      if pRun.Written then
        Writeln('written ', pPlan.Plan.FileName);
      for VBackup in pRun.Backups do
        Writeln('backup ', VBackup);
    end;
    Exit;
  end;
  VRoot := TJSONObject.ParseJSONValue(RenderCalcGenJson(pPlan)) as TJSONObject;
  try
    VRoot.AddPair('mode', if not pOptions.Write then 'dry-run' else if pOptions.SelectFile <> '' then 'select' else 'apply');
    VRoot.AddPair('applied', TJSONNumber.Create(pRun.Applied));
    VRoot.AddPair('written', TJSONBool.Create(pRun.Written));
    VBackups := TJSONArray.Create;
    VRoot.AddPair('backups', VBackups);
    for VBackup in pRun.Backups do
      VBackups.Add(VBackup);
    Writeln(VRoot.ToJSON);
  finally
    VRoot.Free;
  end;
end;

function RunOptions(const pPath: string; const pOptions: TRunOptions): Integer;
var
  VRepo: TFDConnection;
  VPlan: TCalcGenPlan;
  VRun: TRunResult;
begin
  if not TFile.Exists(pOptions.DfmFile) then
    raise ECalcGenError.Create('the DFM does not exist: ' + pOptions.DfmFile);
  if not TFile.Exists(pPath) then
    raise ERepoError.Create('the repository does not exist (run repo init first): ' + pPath);
  VRun := Default(TRunResult);
  VRepo := OpenRepository(pPath, True);
  try
    VPlan := PlanCalcGen(VRepo, pOptions.DfmFile, pOptions.UnitFile, pOptions.Dataset);
    if pOptions.Write then
      VRun := WriteUnit(VRepo, VPlan, pOptions);
  finally
    VRepo.Free;
  end;
  PrintResult(VPlan, pOptions, VRun);
  Result := if CalcGenRefused(VPlan) > 0 then EXIT_FAIL else EXIT_OK;
end;

function RunRepoCalcGenVerb(const pSub, pPath: string; pJson: Boolean): Integer;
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
      Result := if (E is EFrChangeSetError) or (E is ECalcGenUsage) then EXIT_USAGE else EXIT_FAIL;
    end;
  end;
end;

end.
