unit DRagLint.CLI.RepoRegen;

{ drag-lint 1.64 -- lane RG-A, RG-CLI (SPEC-db-regeneration section 9): `repo regen-plan` and `repo regen-verify`,
  the CLI adapter of DRagLint.FieldRepo.RegenPlan / RegenVerify(Fb): flag reading, argument checks, the plan
  directory write, the printed report and the exit codes (0 ok, 1 differences / BLOCKED present, 2 error / refused).
  `repo regen-build` is RG-PUMP's (1.65) and is not here. Both verbs only READ the repository and every database. }

interface

const
  /// <summary>The sub-verb list fragment this unit adds to `repo` (appended to SUB_VERBS).</summary>
  REPO_REGEN_SUBS = ', regen-plan, regen-verify';

type
  /// <summary>The flags of the two verbs, parsed from the command line (or from a test's array).</summary>
  TRegenArgs = record
    /// <summary>--source: FireDAC connection string of the source database.</summary>
    Source: string;
    /// <summary>--target: FireDAC connection string of the regenerated database (regen-verify).</summary>
    Target: string;
    /// <summary>--plan-dir: the plan directory regen-verify checks.</summary>
    PlanDir: string;
    /// <summary>--output: the plan directory regen-plan writes.</summary>
    Output: string;
    /// <summary>--seed-dir: folder of TABLE.csv seed files.</summary>
    SeedDir: string;
    /// <summary>--select: change ids and / or all.</summary>
    Select: string;
    /// <summary>--backup-manifest: the backup manifest --for-swap reads; '' = %LOCALAPPDATA%\drag-lint\db-backups.json.</summary>
    Manifest: string;
    /// <summary>--for-swap: also check the backup rule and print the swap card.</summary>
    ForSwap: Boolean;
    /// <summary>--json: one JSON summary object on stdout.</summary>
    Json: Boolean;
  end;

/// <summary>True for a sub-verb this unit runs that needs a repository (regen-plan).</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True for regen-plan (any case).</returns>
function IsRepoRegenPlanSub(const pSub: string): Boolean;

/// <summary>True for regen-verify, which reads no repository (dispatch it before the repository path is resolved).</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True for regen-verify (any case).</returns>
function IsRepoRegenVerifySub(const pSub: string): Boolean;

/// <summary>Reads the regen flags from an argument list.</summary>
/// <param name="pArgs">Arguments as on the command line (flags followed by their values).</param>
/// <returns>The flags; absent ones are '' / False.</returns>
function ParseRegenArgs(const pArgs: TArray<string>): TRegenArgs;

/// <summary>Runs regen-plan with parsed flags: reads the repository, optionally the source (read only), writes the plan
/// directory and prints the summary.</summary>
/// <param name="pRepoPath">The resolved repository file.</param>
/// <param name="pArgs">The flags; --output is required.</param>
/// <returns>0 = plan written, nothing BLOCKED; 1 = plan written, BLOCKED changes present; 2 = refused (no --output, the
/// repository lacks schema-8 facts, unknown --select id, a refused connection string, a plan directory a build has
/// started from, a missing --seed-dir).</returns>
/// <remarks>Not thread-safe; main thread only.</remarks>
function RunRepoRegenPlan(const pRepoPath: string; const pArgs: TRegenArgs): Integer;

/// <summary>Runs regen-verify with parsed flags and prints every finding.</summary>
/// <param name="pArgs">The flags; --plan-dir, --source and --target are required; --for-swap reads --backup-manifest (default:
/// the repo backup manifest in %LOCALAPPDATA%\drag-lint).</param>
/// <returns>0 = the target equals the plan (and, with --for-swap, the backup rule holds: the swap card is printed);
/// 1 = findings; 2 = refused or error (stale plan directory, same database twice, refused connection string, no
/// verified backup newer than the source's last write, a database that is missing or cannot be opened or read, e.g. a
/// source with an ARRAY column; the reason goes to stderr).</returns>
/// <remarks>Read only on both databases. Not thread-safe; main thread only.</remarks>
function RunRepoRegenVerify(const pArgs: TRegenArgs): Integer;

/// <summary>`drag-lint repo regen-plan (--repo F | --project P) [--source CONN] [--seed-dir D] [--select ids|all]
/// --output DIR [--json]`.</summary>
/// <param name="pRepoPath">Resolved repository file.</param>
/// <returns>As RunRepoRegenPlan.</returns>
function RunRepoRegenPlanVerb(const pRepoPath: string): Integer;

/// <summary>`drag-lint repo regen-verify --plan-dir DIR --source CONN --target CONN [--for-swap --backup-manifest F]
/// [--json]`.</summary>
/// <returns>As RunRepoRegenVerify.</returns>
function RunRepoRegenVerifyVerb: Integer;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.FbImport,
  DRagLint.FieldRepo.BackupManifest,
  DRagLint.FieldRepo.RegenRepoRead,
  DRagLint.FieldRepo.RegenPlan,
  DRagLint.FieldRepo.RegenVerify,
  DRagLint.FieldRepo.RegenVerifyFb,
  DRagLint.Sql.FbConnString;

const
  SUB_PLAN = 'regen-plan';
  SUB_VERIFY = 'regen-verify';
  EXIT_OK = 0;
  EXIT_DIFF = 1;
  EXIT_REFUSED = 2;
  SEED_EXT = '.csv';
  STAMP_FORMAT = 'yyyymmdd-hhnn';
  { where repo backup records its backups (see its --help line) }
  DEFAULT_MANIFEST = 'drag-lint\db-backups.json';

function IsRepoRegenPlanSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_PLAN);
end;

function IsRepoRegenVerifySub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_VERIFY);
end;

function ParseRegenArgs(const pArgs: TArray<string>): TRegenArgs;
var
  i: Integer;

  function NextValue: string;
  begin
    Result := '';
    if i < High(pArgs) then
    begin
      Inc(i);
      Result := pArgs[i];
    end;
  end;

begin
  Result := Default(TRegenArgs);
  i := 0;
  while i <= High(pArgs) do
  begin
    if SameText(pArgs[i], '--source') then
      Result.Source := NextValue
    else if SameText(pArgs[i], '--target') then
      Result.Target := NextValue
    else if SameText(pArgs[i], '--plan-dir') then
      Result.PlanDir := NextValue
    else if SameText(pArgs[i], '--output') then
      Result.Output := NextValue
    else if SameText(pArgs[i], '--seed-dir') then
      Result.SeedDir := NextValue
    else if SameText(pArgs[i], '--select') then
      Result.Select := NextValue
    else if SameText(pArgs[i], '--backup-manifest') then
      Result.Manifest := NextValue
    else if SameText(pArgs[i], '--for-swap') then
      Result.ForSwap := True
    else if SameText(pArgs[i], '--json') then
      Result.Json := True;
    Inc(i);
  end;
end;

function CommandLine: TArray<string>;
var
  i: Integer;
begin
  Result := nil;
  for i := 1 to ParamCount do
    Result := Result + [ParamStr(i)];
end;

function Refuse(const pVerb, pText: string): Integer;
begin
  Writeln(ErrOutput, 'repo ', pVerb, ': ', pText);
  Result := EXIT_REFUSED;
end;

function JsonText(const pText: string): string;
begin
  Result := '"' + StringReplace(StringReplace(pText, '\', '\\', [rfReplaceAll]), '"', '\"', [rfReplaceAll]) + '"';
end;

function SeedTables(const pDir: string): TArray<string>;
var
  VFile: string;
begin
  Result := nil;
  for VFile in TDirectory.GetFiles(pDir, '*' + SEED_EXT) do
    Result := Result + [ChangeFileExt(ExtractFileName(VFile), '').ToUpper];
end;

procedure ReadSource(const pConnection: string; var pInput: TRgPlanInput);
var
  VConn: TFDConnection;
  VDatabase: string;
begin
  RequireFbConnectionSafe(pConnection);
  VConn := OpenSourceConnection(pConnection, VDatabase);
  try
    ReadSourceForPlan(VConn, pInput.Source, pInput.Procedural, pInput.RowCounts);
  finally
    VConn.Free;
  end;
  pInput.HasSource := True;
  pInput.HasProcedural := True;
  pInput.SourceName := VDatabase;
end;

procedure PrintPlan(const pPlan: TRgPlan; const pArgs: TRegenArgs);
var
  VChange: TRgChange;
begin
  if pArgs.Json then
  begin
    Writeln(Format('{"plan_dir": %s, "plan_hash": %s, "changes": %d, "blocked": %d, "left_out": %d}',
      [JsonText(ExpandFileName(pArgs.Output)), JsonText(pPlan.Hash), Length(pPlan.Changes), pPlan.BlockedCount,
      Length(pPlan.Skipped)]));
    Exit;
  end;
  for VChange in pPlan.Changes do
    if VChange.Blocked then
      Writeln('BLOCKED ', VChange.Id, ' -- ', VChange.Reason, (if VChange.Selected then ' (SELECTED)' else ''));
  Writeln(Format('wrote plan %s: %d change(s), %d BLOCKED, %d left out; plan hash %s; review report.txt',
    [ExpandFileName(pArgs.Output), Length(pPlan.Changes), pPlan.BlockedCount, Length(pPlan.Skipped), pPlan.Hash]));
end;

{ '' when the regen-plan arguments are usable, else what is wrong with them }
function PlanUsageError(const pRepoPath: string; const pArgs: TRegenArgs): string;
begin
  Result := '';
  if pArgs.Output = '' then
    Result := 'give --output <plan directory> (there is no default)'
  else if (pArgs.SeedDir <> '') and not TDirectory.Exists(pArgs.SeedDir) then
    Result := 'the --seed-dir folder does not exist: ' + pArgs.SeedDir
  else if not TFile.Exists(pRepoPath) then
    Result := 'the repository does not exist: ' + pRepoPath;
end;

function RunRepoRegenPlan(const pRepoPath: string; const pArgs: TRegenArgs): Integer;
var
  VRepo: TFDConnection;
  VInput: TRgPlanInput;
  VPlan: TRgPlan;
  VError: string;
begin
  VError := PlanUsageError(pRepoPath, pArgs);
  if VError <> '' then
    Exit(Refuse(SUB_PLAN, VError));
  try
    VInput := Default(TRgPlanInput);
    VRepo := OpenRepository(pRepoPath, True);
    try
      VInput.Repo := ReadRepoSchemaModel(VRepo);
    finally
      VRepo.Free;
    end;
    VInput.RepoName := pRepoPath;
    VInput.Select := pArgs.Select;
    if pArgs.SeedDir <> '' then
      VInput.SeedTables := SeedTables(pArgs.SeedDir);
    if pArgs.Source <> '' then
      ReadSource(pArgs.Source, VInput);
    VPlan := BuildRegenPlan(VInput);
    WriteRegenPlan(VPlan, ExpandFileName(pArgs.Output));
  except
    on E: Exception do
      if (E is ERgRepoReadError) or (E is ERgPlanError) or (E is EFbConnStringError) then
        Exit(Refuse(SUB_PLAN, E.Message))
      else
        raise;
  end;
  PrintPlan(VPlan, pArgs);
  Result := if VPlan.BlockedCount > 0 then EXIT_DIFF else EXIT_OK;
end;

function SourceFile(const pConnection: string): string;
var
  VPair: string;
begin
  Result := '';
  for VPair in pConnection.Split([';']) do
    if SameText(Trim(VPair.Split(['='])[0]), 'Database') then
      Result := Trim(Copy(VPair, Pos('=', VPair) + 1, MaxInt));
end;

function SwapRuleHolds(const pArgs: TRegenArgs; out pReason: string): Boolean;
var
  VFile, VManifest: string;
begin
  pReason := '';
  VFile := SourceFile(pArgs.Source);
  VManifest := if pArgs.Manifest <> '' then pArgs.Manifest
    else TPath.Combine(GetEnvironmentVariable('LOCALAPPDATA'), DEFAULT_MANIFEST);
  if not TFile.Exists(VManifest) then
    pReason := 'the backup manifest does not exist: ' + VManifest + ' (spec 5.7: --for-swap needs a verified backup ' +
      'newer than the last write; take one with repo backup, or give --backup-manifest)'
  else if not TFile.Exists(VFile) then
    pReason := '--for-swap needs the source as a local file to see its last write: ' + VFile
  else if not BackupCoversSource(ReadBackupManifest(VManifest), VFile, TFile.GetLastWriteTimeUtc(VFile)) then
    pReason := 'no verified backup of ' + VFile + ' newer than its last write in ' + VManifest + ': take one (repo backup) first';
  Result := pReason = '';
end;

procedure PrintVerify(const pResult: TRgVerifyResult; const pArgs: TRegenArgs);
var
  VItem: TRgVerifyItem;
  VLine: string;
begin
  if pArgs.Json then
  begin
    Writeln(Format('{"plan_hash": %s, "tables_compared": %d, "findings": %d}', [JsonText(pResult.PlanHash),
      pResult.TablesCompared, Length(pResult.Items)]));
    Exit;
  end;
  for VItem in pResult.Items do
    Writeln(VerifyItemText(VItem));
  Writeln(Format('regen-verify: %d finding(s), %d table(s) compared, plan hash %s', [Length(pResult.Items),
    pResult.TablesCompared, pResult.PlanHash]));
  if pArgs.ForSwap and (Length(pResult.Items) = 0) then
    for VLine in SwapCard(SourceFile(pArgs.Source), SourceFile(pArgs.Target),
      FormatDateTime(STAMP_FORMAT, Now)) do
      Writeln(VLine);
end;

function RunRepoRegenVerify(const pArgs: TRegenArgs): Integer;
var
  VResult: TRgVerifyResult;
  VReason: string;
begin
  if (pArgs.PlanDir = '') or (pArgs.Source = '') or (pArgs.Target = '') then
    Exit(Refuse(SUB_VERIFY, 'give --plan-dir <plan directory> --source "Database=..." --target "Database=..."'));
  if pArgs.ForSwap and not SwapRuleHolds(pArgs, VReason) then
    Exit(Refuse(SUB_VERIFY, VReason));
  try
    VResult := RunRegenVerify(pArgs.PlanDir, pArgs.Source, pArgs.Target);
  except
    on E: ERgVerifyError do
      Exit(Refuse(SUB_VERIFY, E.Message));
    on E: EFbConnStringError do
      Exit(Refuse(SUB_VERIFY, E.Message));
    { FIX165 item 1: a missing or unreachable database and a source the verifier cannot read (an ARRAY column) escaped to the
      top-level handler as "FATAL", exit 3. The documented contract is exit 2 with the reason. }
    on E: Exception do
      Exit(Refuse(SUB_VERIFY, E.ClassName + ': ' + E.Message));
  end;
  PrintVerify(VResult, pArgs);
  Result := if Length(VResult.Items) = 0 then EXIT_OK else EXIT_DIFF;
end;

function RunRepoRegenPlanVerb(const pRepoPath: string): Integer;
begin
  Result := RunRepoRegenPlan(pRepoPath, ParseRegenArgs(CommandLine));
end;

function RunRepoRegenVerifyVerb: Integer;
begin
  Result := RunRepoRegenVerify(ParseRegenArgs(CommandLine));
end;

end.
