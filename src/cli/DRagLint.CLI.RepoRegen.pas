unit DRagLint.CLI.RepoRegen;

{ drag-lint 1.64 -- lane RG-A, RG-CLI (SPEC-db-regeneration section 9): `repo regen-plan` and `repo regen-verify`,
  the CLI adapter of DRagLint.FieldRepo.RegenPlan / RegenVerify(Fb): flag reading, argument checks, the plan
  directory write, the printed report and the exit codes (0 ok, 1 differences / BLOCKED present, 2 error / refused).
  v165 RG-B adds `repo regen-build` (RG-PUMP, DRagLint.FieldRepo.RegenBuildFb): the only regen verb that writes, and only a
  NEW local database file plus the plan directory's journal.txt / dropped\; regen-plan and regen-verify only READ.
  v167 RG-D: the three verbs are public. A verified regen-build --apply with a source prints the owner's next steps
  (backup, regen-verify --for-swap, the swap card); no verb ever replaces, renames or shuts down a database. }

interface

const
  /// <summary>The sub-verb list fragment this unit adds to `repo` (appended to SUB_VERBS).</summary>
  REPO_REGEN_SUBS = ', regen-plan, regen-verify, regen-build, ddl';

type
  /// <summary>The flags of the two verbs, parsed from the command line (or from a test's array).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.RepoRegen.pas) ?, DRagLint.CLI.RepoRegen.ParseRegenArgs (DRagLint.CLI.RepoRegen.pas), DRagLint.CLI.RepoRegen.PlanUsageError (DRagLint.CLI.RepoRegen.pas) ?, DRagLint.CLI.RepoRegen.PrintPlan (DRagLint.CLI.RepoRegen.pas) ?, DRagLint.CLI.RepoRegen.RunRepoRegenPlan (DRagLint.CLI.RepoRegen.pas) ? (+5 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoRegen</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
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
    /// <summary>--apply: regen-build builds; without it a dry run.</summary>
    Apply: Boolean;
    /// <summary>--discard: regen-build deletes a target its plan's journal created.</summary>
    Discard: Boolean;
    /// <summary>--via-modules (1.67, experimental): regen-build moves the rows through the data modules
    /// (modules\dl-data-firebird.exe) with one durable batch per transaction and a BATCH journal line each.</summary>
    ViaModules: Boolean;
    /// <summary>--phase 1|2|3 (repo ddl, 2.5): write only that phase file; 0 = all three.</summary>
    Phase: Integer;
    /// <summary>--constraints-late (repo ddl, 2.5): NOT NULL / DEFAULT / domain CHECKs go to phase 3.</summary>
    ConstraintsLate: Boolean;
    /// <summary>True when --phase was given with a value other than 1, 2 or 3.</summary>
    PhaseInvalid: Boolean;
    /// <summary>--none-record (repo ddl, 2.6, repeatable): '&lt;TABLE&gt;:&lt;COLUMN&gt;=&lt;value&gt;;...' or '&lt;TABLE&gt;:off'.</summary>
    NoneRecords: TArray<string>;
    /// <summary>--save (repo ddl, 2.6): keep the --none-record values in the repository.</summary>
    Save: Boolean;
  end;

/// <summary>True for a sub-verb this unit runs that needs a repository (regen-plan).</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True for regen-plan (any case).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.DispatchRepo (DRagLint.CLI.Repo.pas), DRagLint.CLI.Repo.IsLaneSub (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: SameText(pSub, SUB_PLAN)</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsRepoRegenPlanSub(const pSub: string): Boolean;

/// <summary>True for regen-verify, which reads no repository (dispatch it before the repository path is resolved).</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True for regen-verify (any case).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.IsLaneSub (DRagLint.CLI.Repo.pas), DRagLint.CLI.Repo.RunRepoVerb (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: SameText(pSub, SUB_VERIFY)</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsRepoRegenVerifySub(const pSub: string): Boolean;

/// <summary>True for regen-build, which reads no repository (dispatch it before the repository path is resolved).</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True for regen-build (any case).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.IsLaneSub (DRagLint.CLI.Repo.pas), DRagLint.CLI.Repo.RunRepoVerb (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: SameText(pSub, SUB_BUILD)</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsRepoRegenBuildSub(const pSub: string): Boolean;

/// <summary>Reads the regen flags from an argument list.</summary>
/// <param name="pArgs">Arguments as on the command line (flags followed by their values).</param>
/// <returns>The flags; absent ones are '' / False.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoRegen.RunRepoDdlVerb (DRagLint.CLI.RepoRegen.pas), DRagLint.CLI.RepoRegen.RunRepoRegenBuildVerb (DRagLint.CLI.RepoRegen.pas), DRagLint.CLI.RepoRegen.RunRepoRegenPlanVerb (DRagLint.CLI.RepoRegen.pas), DRagLint.CLI.RepoRegen.RunRepoRegenVerifyVerb (DRagLint.CLI.RepoRegen.pas)</para>
/// <para>Calls: Default, DRagLint.CLI.RepoRegen.ParseRegenArgs.NextValue, System.SysUtils.SameText/2, System.SysUtils.StrToIntDef</para>
/// <para>Returns: Default(TRegenArgs)</para>
/// <para>Complexity: 20 (cyclomatic, outer body), 56 lines (full implementation)</para>
/// <seealso cref="DRagLint.CLI.RepoRegen.ParseRegenArgs.NextValue"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <seealso cref="System.SysUtils.StrToIntDef"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ParseRegenArgs(const pArgs: TArray<string>): TRegenArgs;

/// <summary>Runs regen-plan with parsed flags: reads the repository, optionally the source (read only), writes the plan
/// directory and prints the summary.</summary>
/// <param name="pRepoPath">The resolved repository file.</param>
/// <param name="pArgs">The flags; --output is required.</param>
/// <returns>0 = plan written, nothing BLOCKED; 1 = plan written, BLOCKED changes present; 2 = refused (no --output, the
/// repository lacks schema-8 facts, unknown --select id, a refused connection string, a plan directory a build has
/// started from, a missing --seed-dir).</returns>
/// <exception cref="ERepoError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.Schema.OpenRepository: Repository not found: %s</exception>
/// <exception cref="ERgPlanError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.RegenPlan.WriteRegenPlan: %s holds %s: a build has started from this plan; write the new plan elsewhere</exception>
/// <exception cref="ERgRepoReadError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.RegenRepoRead.ReadRepoSchemaModel: the repository holds no schema-8 facts (DL_META schema_facts_version is not 8):; via DRagLint.FieldRepo.RegenRepoRead.ReadRepoSchemaModel: the repository is schema %d; regeneration needs schema %d (run repo migrate)</exception>
/// <remarks>
/// Not thread-safe; main thread only.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoRegen.RunRepoRegenPlanVerb (DRagLint.CLI.RepoRegen.pas)</para>
/// <para>Calls: Default, DRagLint.CLI.RepoRegen.PlanUsageError, DRagLint.CLI.RepoRegen.PrintPlan, DRagLint.CLI.RepoRegen.ReadSource, DRagLint.CLI.RepoRegen.Refuse, DRagLint.CLI.RepoRegen.SeedTables, DRagLint.FieldRepo.NoneRecord.LoadNoneRecords, DRagLint.FieldRepo.RegenPlan.BuildRegenPlan, DRagLint.FieldRepo.RegenPlan.WriteRegenPlan, DRagLint.FieldRepo.RegenRepoRead.ReadRepoSchemaModel, DRagLint.FieldRepo.Schema.OpenRepository, System.SysUtils.ExpandFileName</para>
/// <para>Returns: Refuse(SUB_PLAN, VError); Refuse(SUB_PLAN, E.Message); Refuse(SUB_PLAN, E.Message + ' (correct or remove it with repo ddl ' + OPT_NONE_RECORD + ' .. --save)'); if VPlan.BlockedCount &gt; 0 then EXIT_DIFF</para>
/// <para>Catches: Exception (re-raise)</para>
/// <seealso cref="DRagLint.CLI.RepoRegen.PlanUsageError"/>
/// <seealso cref="DRagLint.CLI.RepoRegen.PrintPlan"/>
/// <seealso cref="DRagLint.CLI.RepoRegen.ReadSource"/>
/// <seealso cref="DRagLint.CLI.RepoRegen.Refuse"/>
/// <seealso cref="DRagLint.CLI.RepoRegen.SeedTables"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRepoRegenPlan(const pRepoPath: string; const pArgs: TRegenArgs): Integer;

/// <summary>Runs regen-verify with parsed flags and prints every finding.</summary>
/// <param name="pArgs">The flags; --plan-dir, --source and --target are required; --for-swap reads --backup-manifest (default:
/// the repo backup manifest in %LOCALAPPDATA%\drag-lint).</param>
/// <returns>0 = the target equals the plan (and, with --for-swap, the backup rule holds: the swap card is printed);
/// 1 = findings; 2 = refused or error (stale plan directory, same database twice, refused connection string, no
/// verified backup newer than the source's last write, a database that is missing or cannot be opened or read, e.g. a
/// source with an ARRAY column; the reason goes to stderr).</returns>
/// <remarks>
/// Read only on both databases. Not thread-safe; main thread only.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoRegen.RunRepoRegenVerifyVerb (DRagLint.CLI.RepoRegen.pas)</para>
/// <para>Calls: DRagLint.CLI.RepoRegen.PrintVerify, DRagLint.CLI.RepoRegen.Refuse, DRagLint.CLI.RepoRegen.SwapRuleHolds, DRagLint.FieldRepo.RegenVerifyFb.RunRegenVerify</para>
/// <para>Returns: Refuse(SUB_VERIFY, 'give --plan-dir &lt;plan directory&gt; --source "Database=..." --target "Database=..."'); Refuse(SUB_VERIFY, VReason); Refuse(SUB_VERIFY, E.Message); Refuse(SUB_VERIFY, E.ClassName + ': ' + E.Message); if Length(VResult.Items) = 0 then EXIT_OK</para>
/// <para>Catches: EFbConnStringError (swallowed); ERgVerifyError (swallowed); Exception (swallowed)</para>
/// <seealso cref="DRagLint.CLI.RepoRegen.PrintVerify"/>
/// <seealso cref="DRagLint.CLI.RepoRegen.Refuse"/>
/// <seealso cref="DRagLint.CLI.RepoRegen.SwapRuleHolds"/>
/// <seealso cref="DRagLint.FieldRepo.RegenVerifyFb.RunRegenVerify"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRepoRegenVerify(const pArgs: TRegenArgs): Integer;

/// <summary>`drag-lint repo regen-plan (--repo F | --project P) [--source CONN] [--seed-dir D] [--select ids|all]
/// --output DIR [--json]`.</summary>
/// <param name="pRepoPath">Resolved repository file.</param>
/// <returns>As RunRepoRegenPlan.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.DispatchRepo (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: DRagLint.CLI.RepoRegen.CommandLine, DRagLint.CLI.RepoRegen.ParseRegenArgs, DRagLint.CLI.RepoRegen.RunRepoRegenPlan</para>
/// <para>Returns: RunRepoRegenPlan(pRepoPath, ParseRegenArgs(CommandLine))</para>
/// <seealso cref="DRagLint.CLI.RepoRegen.CommandLine"/>
/// <seealso cref="DRagLint.CLI.RepoRegen.ParseRegenArgs"/>
/// <seealso cref="DRagLint.CLI.RepoRegen.RunRepoRegenPlan"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRepoRegenPlanVerb(const pRepoPath: string): Integer;

/// <summary>`drag-lint repo regen-verify --plan-dir DIR --source CONN --target CONN [--for-swap --backup-manifest F]
/// [--json]`.</summary>
/// <returns>As RunRepoRegenVerify.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.RunRepoVerb (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: DRagLint.CLI.RepoRegen.CommandLine, DRagLint.CLI.RepoRegen.ParseRegenArgs, DRagLint.CLI.RepoRegen.RunRepoRegenVerify</para>
/// <para>Returns: RunRepoRegenVerify(ParseRegenArgs(CommandLine))</para>
/// <seealso cref="DRagLint.CLI.RepoRegen.CommandLine"/>
/// <seealso cref="DRagLint.CLI.RepoRegen.ParseRegenArgs"/>
/// <seealso cref="DRagLint.CLI.RepoRegen.RunRepoRegenVerify"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRepoRegenVerifyVerb: Integer;

/// <summary>Runs regen-build with parsed flags: a dry run, the build (--apply) or the discard of a target (--discard).</summary>
/// <param name="pArgs">The flags; --plan-dir and --target are required; --source when the plan has one; --seed-dir when the
/// load map has seed tables.</param>
/// <returns>0 = built and verified with 0 findings (dry run: nothing BLOCKED; --discard: deleted); 1 = verify findings
/// (dry run: BLOCKED changes in the plan); 2 = refused or failed (the target is then INCOMPLETE: --discard).</returns>
/// <remarks>
/// Writes only a NEW local database file and journal.txt / dropped\ in the plan directory; the source is read only.
/// A build with --apply and a --source that ends verified with 0 findings then prints (text mode only) the owner's next
/// steps: a verified repo backup, regen-verify --for-swap on this plan directory, the swap card by hand. Connection
/// strings appear there as placeholders, never echoed (they carry a password). It never replaces a database.
/// Not thread-safe; main thread only.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoRegen.RunRepoRegenBuildVerb (DRagLint.CLI.RepoRegen.pas)</para>
/// <para>Calls: Default, DRagLint.CLI.RepoRegen.JsonText, DRagLint.CLI.RepoRegen.PrintNextSteps, DRagLint.CLI.RepoRegen.Refuse, DRagLint.FieldRepo.RegenBuildFb.DiscardRegenTarget, DRagLint.FieldRepo.RegenBuildFb.RunRegenBuild, System.SysUtils.BoolToStr, System.SysUtils.Format/2, System.SysUtils.TStringHelper.ToLower/0, Writeln</para>
/// <para>Returns: Refuse(SUB_BUILD, '--discard and --apply exclude each other'); Refuse(SUB_BUILD, E.Message); EXIT_OK; VResult.ExitCode</para>
/// <para>Complexity: 12 (cyclomatic, outer body), 45 lines (full implementation)</para>
/// <para>Catches: ERgBuildError (swallowed)</para>
/// <seealso cref="DRagLint.CLI.RepoRegen.JsonText"/>
/// <seealso cref="DRagLint.CLI.RepoRegen.PrintNextSteps"/>
/// <seealso cref="DRagLint.CLI.RepoRegen.Refuse"/>
/// <seealso cref="DRagLint.FieldRepo.RegenBuildFb.DiscardRegenTarget"/>
/// <seealso cref="DRagLint.FieldRepo.RegenBuildFb.RunRegenBuild"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRepoRegenBuild(const pArgs: TRegenArgs): Integer;

/// <summary>`drag-lint repo regen-build --plan-dir DIR --target CONN [--source CONN] [--seed-dir D] [--apply | --discard]
/// [--via-modules] [--json]` (1.65; public since 1.67; --via-modules 1.67, experimental).</summary>
/// <returns>As RunRepoRegenBuild.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.RunRepoVerb (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: DRagLint.CLI.RepoRegen.CommandLine, DRagLint.CLI.RepoRegen.ParseRegenArgs, DRagLint.CLI.RepoRegen.RunRepoRegenBuild</para>
/// <para>Returns: RunRepoRegenBuild(ParseRegenArgs(CommandLine))</para>
/// <seealso cref="DRagLint.CLI.RepoRegen.CommandLine"/>
/// <seealso cref="DRagLint.CLI.RepoRegen.ParseRegenArgs"/>
/// <seealso cref="DRagLint.CLI.RepoRegen.RunRepoRegenBuild"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRepoRegenBuildVerb: Integer;

/// <summary>True for repo ddl (2.5, ORMDDL25), which needs a repository.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True for ddl (any case).</returns>
function IsRepoDdlSub(const pSub: string): Boolean;

/// <summary>`drag-lint repo ddl (--repo F | --project P) --output DIR [--phase 1|2|3] [--constraints-late]
/// [--none-record "&lt;TABLE&gt;:&lt;COLUMN&gt;=&lt;value&gt;;..." ... [--save]] [--json]`.</summary>
/// <param name="pRepoPath">Resolved repository file.</param>
/// <returns>As RunRepoDdl.</returns>
function RunRepoDdlVerb(const pRepoPath: string): Integer;

implementation

uses
  DRagLint.Core.CmdArgs, DRagLint.Core.DirWalk, DRagLint.Core.OutputEncoding,
  System.SysUtils,
  System.IOUtils,
  FireDAC.Comp.Client,
  DRagLint.Core.Model, { JsonEscape }
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.FbImport,
  DRagLint.FieldRepo.BackupManifest,
  DRagLint.FieldRepo.RegenRepoRead,
  DRagLint.FieldRepo.RegenPlan,
  DRagLint.FieldRepo.RegenVerify,
  DRagLint.FieldRepo.RegenVerifyFb,
  DRagLint.FieldRepo.RegenBuild,
  DRagLint.FieldRepo.RegenBuildFb,
  DRagLint.FieldRepo.RegenSql,
  DRagLint.FieldRepo.RegenDdl,
  DRagLint.FieldRepo.NoneRecord,  // dl:ok uses-global-census@28b0 -- REVIEWED 2026-12-24 ORMNONE26: the word off has one source, the unit that reads it; the usage message names it
  DRagLint.Sql.FbConnString;

const
  SUB_PLAN = 'regen-plan';
  SUB_VERIFY = 'regen-verify';
  SUB_BUILD = 'regen-build';
  SUB_DDL = 'ddl';
  PHASE_LAST = 3;
  OPT_NONE_RECORD = '--none-record';
  EXIT_OK = 0;
  EXIT_DIFF = 1;
  EXIT_REFUSED = 2;
  SEED_EXT = '.csv';
  STAMP_FORMAT = 'yyyymmdd-hhnn';
  { where repo backup records its backups (see its --help line) }
  DEFAULT_MANIFEST = 'drag-lint\db-backups.json';
  { v167 RG-D: the owner's next steps after a verified build; the connections stay placeholders (they carry a password) }
  NEXT_STEPS_HEAD = 'next (owner steps; drag-lint never replaces a database -- the swap is yours):';
  NEXT_STEP_BACKUP = '  1. drag-lint repo backup --connection "<source connection>" --verify full';
  NEXT_STEP_VERIFY = '  2. drag-lint repo regen-verify --plan-dir %s --source "<source connection>" --target "<target connection>" --for-swap';
  NEXT_STEP_SWAP = '  3. follow the SWAP CARD it prints, by hand';

function IsRepoRegenPlanSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_PLAN);
end;

function IsRepoRegenVerifySub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_VERIFY);
end;

function IsRepoRegenBuildSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_BUILD);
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
    else if SameText(pArgs[i], '--output') or SameText(pArgs[i], '--out') then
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
      Result.Json := True
    else if SameText(pArgs[i], '--apply') then
      Result.Apply := True
    else if SameText(pArgs[i], '--discard') then
      Result.Discard := True
    else if SameText(pArgs[i], '--via-modules') then
      Result.ViaModules := True
    else if SameText(pArgs[i], '--constraints-late') then
      Result.ConstraintsLate := True
    else if SameText(pArgs[i], OPT_NONE_RECORD) then
      Result.NoneRecords := Result.NoneRecords + [NextValue]
    else if SameText(pArgs[i], '--save') then
      Result.Save := True
    else if SameText(pArgs[i], '--phase') then
    begin
      Result.Phase := StrToIntDef(NextValue, -1);
      Result.PhaseInvalid := (Result.Phase < 1) or (Result.Phase > PHASE_LAST);
    end;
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
  Result := '"' + JsonEscape(pText) + '"';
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

{ Utf8StatementsOf, on stderr: whoever runs the file with isql must say which character set it has }
procedure NameUtf8Statements(const pStatements: TArray<string>);
const
  SHOWN = 10;
begin
  if pStatements = nil then
    Exit;
  Writeln(ErrOutput, Format('note: %d statement(s) hold a character above 127; the file is UTF-8 without a byte order mark, run it with ' +
    'isql -ch UTF8:', [Length(pStatements)]));
  for var VLine: string in Copy(pStatements, 0, SHOWN) do
    Writeln(ErrOutput, '  ' + VLine);
  if Length(pStatements) > SHOWN then
    Writeln(ErrOutput, Format('  and %d more', [Length(pStatements) - SHOWN]));
end;

procedure PrintPlan(const pPlan: TRgPlan; const pArgs: TRegenArgs);
var
  VChange: TRgChange;
begin
  NameUtf8Statements(pPlan.Utf8Statements);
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
      VInput.NoneRecords := LoadNoneRecords(VRepo);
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
      else if E is ENoneRecordError then
        Exit(Refuse(SUB_PLAN, E.Message + ' (correct or remove it with repo ddl ' + OPT_NONE_RECORD + ' .. --save)'))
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

{ v167 RG-D: printed after a verified build that has a source -- what is left is the owner's, drag-lint runs none of it }
procedure PrintNextSteps(const pPlanDir: string);
begin
  Writeln(NEXT_STEPS_HEAD);
  Writeln(NEXT_STEP_BACKUP);
  Writeln(Format(NEXT_STEP_VERIFY, [if pPlanDir.Contains(' ') then '"' + pPlanDir + '"' else pPlanDir]));
  Writeln(NEXT_STEP_SWAP);
end;

function RunRepoRegenBuild(const pArgs: TRegenArgs): Integer;
var
  VOptions: TRgBuildOptions;
  VResult: TRgBuildResult;
  VJson: Boolean;
begin
  if (pArgs.PlanDir = '') or (pArgs.Target = '') then
    Exit(Refuse(SUB_BUILD, 'give --plan-dir <plan directory> --target "Database=<new local file>;..." [--source "..."] ' +
      '[--seed-dir <folder>] [--apply | --discard] [--via-modules]'));
  if pArgs.Discard then
  begin
    if pArgs.Apply then
      Exit(Refuse(SUB_BUILD, '--discard and --apply exclude each other'));
    try
      Writeln('discarded ', DiscardRegenTarget(pArgs.PlanDir, pArgs.Target));
    except
      on E: ERgBuildError do
        Exit(Refuse(SUB_BUILD, E.Message));
    end;
    Exit(EXIT_OK);
  end;
  VOptions := Default(TRgBuildOptions);
  VOptions.PlanDir := pArgs.PlanDir;
  VOptions.Source := pArgs.Source;
  VOptions.Target := pArgs.Target;
  VOptions.SeedDir := pArgs.SeedDir;
  VOptions.Apply := pArgs.Apply;
  VOptions.ViaModules := pArgs.ViaModules;
  VJson := pArgs.Json;
  VResult := RunRegenBuild(VOptions,
    procedure(pLine: string)
    begin
      if not VJson then
        Writeln(pLine);
    end);
  if VJson then
    Writeln(Format('{"plan_hash": %s, "created": %s, "tables": %d, "verified": %s, "findings": %d, "failed": %s, ' +
      '"via_modules": %s, "exit": %d}', [JsonText(VResult.PlanHash), BoolToStr(VResult.Created, True).ToLower,
      Length(VResult.Tables), BoolToStr(VResult.Verified, True).ToLower, Length(VResult.Verify.Items),
      JsonText(VResult.Failed), BoolToStr(pArgs.ViaModules, True).ToLower, VResult.ExitCode]))
  else if VResult.ExitCode = EXIT_REFUSED then
    Writeln(ErrOutput, 'repo ', SUB_BUILD, ': ', VResult.Failed)
  else if pArgs.Apply and VResult.Verified and (VResult.ExitCode = EXIT_OK) and (pArgs.Source <> '') then
    PrintNextSteps(pArgs.PlanDir);
  Result := VResult.ExitCode;
end;

function RunRepoRegenVerifyVerb: Integer;
begin
  Result := RunRepoRegenVerify(ParseRegenArgs(CommandLine));
end;

function RunRepoRegenBuildVerb: Integer;
begin
  Result := RunRepoRegenBuild(ParseRegenArgs(CommandLine));
end;

function IsRepoDdlSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_DDL);
end;

{ --save: the records of this run become repository data }
procedure KeepNoneRecords(const pRepoPath: string; const pRecords: TArray<TNoneRecord>);
begin
  var VRepo: TFDConnection := OpenRepository(pRepoPath, False);
  try
    SaveNoneRecords(VRepo, pRecords);
  finally
    VRepo.Free;
  end;
end;

/// <summary>Runs repo ddl with parsed flags: reads the repository's schema-8 facts and writes the phase files of a NEW
/// empty Firebird 4 database into --output: ddl-1-tables.sql (domains, tables, computed columns, primary keys),
/// ddl-2-sequences.sql (sequences), ddl-3-constraints.sql (unique keys, checks, foreign keys, secondary indices,
/// comments; with --constraints-late first the NOT NULL / DEFAULT / domain CHECK statements). 2.6: the none records, saved
/// ones and those of --none-record, are INSERT statements at the end of ddl-2-sequences.sql.</summary>
/// <param name="pRepoPath">The resolved repository file.</param>
/// <param name="pArgs">The flags; --output is required; --phase writes one file only; --save keeps the --none-record
/// values in the repository after the files were built.</param>
/// <returns>0 = written; 2 = refused (no --output, a --phase other than 1 / 2 / 3, the repository lacks schema-8
/// facts, a type or constraint without a DDL clause, a none record that does not fit its table, --save without
/// --none-record); nothing is written then.</returns>
/// <remarks>Reads only the repository (writes it with --save); opens no database. Not thread-safe; main thread only.</remarks>
function RunRepoDdl(const pRepoPath: string; const pArgs: TRegenArgs): Integer;
var
  VRepo: TFDConnection;
  VInput: TRgPlanInput;
  VNoneRun: TArray<TNoneRecord>;
  VNone: TArray<TNoneRecord>;
  VPlan: TRgPlan;
  VFiles: TArray<TRgDdlFile>;
  VFile: TRgDdlFile;
  VDir: string;
  VPath: string;
  VWritten: Integer;
  VGaps: TArray<string>;
begin
  if pArgs.Output = '' then
    Exit(Refuse(SUB_DDL, 'give --output <folder> (the phase files go there; there is no default)'));
  if pArgs.PhaseInvalid then
    Exit(Refuse(SUB_DDL, '--phase takes 1, 2 or 3'));
  if pArgs.Save and (pArgs.NoneRecords = nil) then
    Exit(Refuse(SUB_DDL, '--save needs ' + OPT_NONE_RECORD + ' "<TABLE>:<COLUMN>=<value>;..." (or "<TABLE>:' + NONE_RECORD_OFF + '")'));
  if not TFile.Exists(pRepoPath) then
    Exit(Refuse(SUB_DDL, 'the repository does not exist: ' + pRepoPath));
  try
    VNoneRun := ParseNoneRecords(pArgs.NoneRecords);
    VInput := Default(TRgPlanInput);
    VRepo := OpenRepository(pRepoPath, True);
    try
      VInput.Repo := ReadRepoSchemaModel(VRepo);
      VNone := MergeNoneRecords(LoadNoneRecords(VRepo), VNoneRun);
    finally
      VRepo.Free;
    end;
    VInput.RepoName := pRepoPath;
    VPlan := BuildRegenPlan(VInput);
    VGaps := NoneRecordGaps(VPlan.Target, VNone);
    VFiles := BuildPhasedDdl(VPlan.Target, pArgs.ConstraintsLate, pRepoPath, VPlan.ByteLiterals, VNone);
  except
    on E: Exception do
    begin
      if not ((E is ERgRepoReadError) or (E is ERgPlanError) or (E is ERgSqlError) or (E is ENoneRecordError)) then
        raise;
      Exit(Refuse(SUB_DDL, E.Message));
    end;
  end;
  if pArgs.Save then
    KeepNoneRecords(pRepoPath, VNoneRun);
  VDir := ExpandFileName(pArgs.Output);
  CreateFolderIfMissing(VDir);
  VWritten := 0;
  for VFile in VFiles do
    if (pArgs.Phase = 0) or (pArgs.Phase = VFile.Phase) then
    begin
      VPath := TPath.Combine(VDir, VFile.Name);
      TFile.WriteAllBytes(VPath, ScriptBytes(VFile.Text));
      NameUtf8Statements(Utf8StatementsOf(VFile.Name, VFile.Statements));
      Inc(VWritten);
      if not pArgs.Json then
        Writeln(Format('phase %d: %s (%d statement(s))', [VFile.Phase, VPath, Length(VFile.Statements) - 2])); { without SET AUTODDL OFF and COMMIT }
    end;
  if (Length(VPlan.ByteLiterals) > 0) and not pArgs.Json then
    Writeln(Format('byte literals: %d note(s) on defaults / checks of one-byte binary columns (listed in the phase 1 header)',
      [Length(VPlan.ByteLiterals)]));
  if (VNone <> nil) and not pArgs.Json then
    Writeln(Format('none records: %d INSERT statement(s) in phase 2, before the foreign keys', [Length(VNone)]));
  for var VGap: string in VGaps do
    Writeln(ErrOutput, 'WARNING: ' + VGap);
  if pArgs.Json then
    Writeln(Format('{"output": %s, "files": %d, "constraints_late": %s, "left_out": %d, "none_records": %d, "none_record_gaps": %d}',
      [JsonText(VDir), VWritten, BoolToStr(pArgs.ConstraintsLate, True).ToLower, Length(VPlan.Skipped), Length(VNone), Length(VGaps)]))
  else if Length(VPlan.Skipped) > 0 then
    Writeln(Format('left out: %d object(s) the repository cannot create (external tables, keys onto missing tables): ' +
      'run repo regen-plan --output <dir> and read report.txt', [Length(VPlan.Skipped)]));
  Result := EXIT_OK;
end;

function RunRepoDdlVerb(const pRepoPath: string): Integer;
begin
  Result := RunRepoDdl(pRepoPath, ParseRegenArgs(CommandLine));
end;

end.
