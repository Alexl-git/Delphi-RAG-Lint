unit DRagLint.CLI.RepoModel;

{ drag-lint 1.53 -- lane FR-MODEL: the `repo` sub-verbs of the repository model v2: migrate, check
  (design 2026-11-22-field-repository-v2-design.md section 4.6). DRagLint.CLI.Repo resolves the repository path
  and dispatches here in ONE line; the flags are read from the command line (ParseArgs only has to accept them). }

interface

uses
  DRagLint.FieldRepo.CalcOrderCheck;

/// <summary>True for the sub-verbs this unit runs: migrate, check.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True when RunRepoModelVerb handles it.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.DispatchRepo (DRagLint.CLI.Repo.pas), DRagLint.CLI.Repo.IsImplementedSub (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: System.StrUtils.MatchText</para>
/// <para>Returns: MatchText(pSub, [SUB_MIGRATE, SUB_CHECK])</para>
/// <seealso cref="System.StrUtils.MatchText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsRepoModelSub(const pSub: string): Boolean;

/// <summary>Runs `repo migrate` or `repo check` on a resolved repository path.</summary>
/// <param name="pSub">migrate or check.</param>
/// <param name="pPath">The repository file (already resolved from --repo / --project).</param>
/// <param name="pJson">--json: machine-readable output (check).</param>
/// <returns>0 = success / clean; 1 = findings (check), a missing file or a usage error.</returns>
/// <remarks>
/// migrate is a dry run unless `--apply` is on the command line; check (1.70) also compares the OnCalcFields handlers of the
/// `--dfm` files (;-separated) with the stored calc dependencies and (1.71) reports a calc field read before it is assigned.
/// Not thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.DispatchRepo (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: DRagLint.CLI.RepoModel.RunCheck, DRagLint.CLI.RepoModel.RunMigrate, System.SysUtils.SameText/2, Writeln</para>
/// <para>Returns: EXIT_FAIL; RunMigrate(pPath); RunCheck(pPath, pJson)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.RepoModel.RunCheck"/>
/// <seealso cref="DRagLint.CLI.RepoModel.RunMigrate"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRepoModelVerb(const pSub, pPath: string; pJson: Boolean): Integer;

/// <summary>The calculated fields an OnCalcFields handler reads before it assigns them, as repo check takes them.</summary>
/// <param name="pUnitFile">The unit of the form.</param>
/// <returns>One row per read; nil = none, or the unit cannot be parsed.</returns>
function EarlyCalcReads(const pUnitFile: string): TArray<TFrEarlyCalcRead>;

implementation

uses
  DRagLint.Core.CmdArgs, System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.Migrate,
  DRagLint.FieldRepo.Check,
  DRagLint.V166.RCE2;

const
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  SUB_MIGRATE = 'migrate';
  SUB_CHECK = 'check';

function CommandLineFlag(const pFlag: string): Boolean;
var
  VI: Integer;
begin
  Result := False;
  for VI := 1 to ParamCount do
    if SameText(ParamStr(VI), pFlag) then
      Exit(True);
end;

{ 1.70 TTSLICE2: the value after a flag, '' when the command line has none. }
function CommandLineValue(const pFlag: string): string;
var
  VI: Integer;
begin
  Result := '';
  for VI := 1 to ParamCount - 1 do
    if SameText(ParamStr(VI), pFlag) then
      Exit(ParamStr(VI + 1));
end;

function IsRepoModelSub(const pSub: string): Boolean;
begin
  Result := MatchText(pSub, [SUB_MIGRATE, SUB_CHECK]);
end;

function RunUndo(const pPath: string; pApply: Boolean): Integer;
var
  VRes: TFrMigrateResult;
begin
  VRes := UndoMigration(pPath, pApply);
  Result := EXIT_OK;
  if VRes.NothingToUndo > 0 then
  begin
    Writeln('nothing to undo: the repository is schema ', VRes.NothingToUndo);
    Exit;
  end;
  Writeln(VRes.Plan);
  if VRes.LongLabels + VRes.SensitiveFields > 0 then
    Writeln(Format('schema 14 has no place for %d long labels and %d sensitive marks: they stay in the backup file only', [VRes.LongLabels,
      VRes.SensitiveFields]));
  if VRes.Applied then
  begin
    Writeln('before-undo backup: ', VRes.BackupFile);
    Writeln(Format('rows kept: %d in %d tables', [VRes.KeptRows, VRes.KeptTables]));
    Writeln('back at schema 14: ', pPath);
  end
  else
    Writeln('dry run: nothing written (use --undo --apply)');
end;

function RunMigrate(const pPath: string): Integer;
var
  VRes: TFrMigrateResult;
  VApply: Boolean;
begin
  VApply := CommandLineFlag('--apply');
  if CommandLineFlag('--undo') then
    Exit(RunUndo(pPath, VApply));
  VRes := MigrateRepository(pPath, VApply);
  if VRes.AlreadyCurrent then
  begin
    Writeln('already at schema ', REPO_SCHEMA_VERSION);
    Exit(EXIT_OK);
  end;
  Writeln(VRes.Plan);
  if VRes.Applied then
  begin
    Writeln('before-migrate backup: ', VRes.BackupFile);
    Writeln(Format('rows kept: %d in %d tables', [VRes.KeptRows, VRes.KeptTables]));
    Writeln('migrated: ', pPath);
    Writeln('a drag-lint before 2.15 refuses this file; repo migrate --undo --apply takes it back to schema 14');
  end
  else
    Writeln('dry run: nothing written (use --apply)');
  Result := EXIT_OK;
end;

{ 1.71: the scan of the lint rule calc-field-read-before-calculated as repo check takes it. }
function EarlyCalcReads(const pUnitFile: string): TArray<TFrEarlyCalcRead>;
var
  VFound: TArray<TRceEarlyCalcRead>;
  VI: Integer;
begin
  VFound := TRce2Checks.EarlyCalcReads(pUnitFile);
  SetLength(Result, Length(VFound));
  for VI := 0 to High(VFound) do
  begin
    Result[VI].Dataset := VFound[VI].Dataset;
    Result[VI].Field := VFound[VI].FieldName;
    Result[VI].Line := VFound[VI].Line;
  end;
end;

function RunCheck(const pPath: string; pJson: Boolean): Integer;
var
  VConn: TFDConnection;
  VFindings: TArray<TFrCheckFinding>;
  VLine: string;
begin
  VConn := OpenRepository(pPath, True);
  try
    VFindings := CheckRepository(VConn, CommandLineValue('--dfm').Split([';'], TStringSplitOptions.ExcludeEmpty), EarlyCalcReads);
  finally
    VConn.Free;
  end;
  if pJson then
    Writeln(RenderCheckJson(VFindings))
  else
    for VLine in RenderCheckText(VFindings) do
      Writeln(VLine);
  Result := if CheckProblems(VFindings) = 0 then EXIT_OK else EXIT_FAIL; // a note (1.71) is no failure
end;

function RunRepoModelVerb(const pSub, pPath: string; pJson: Boolean): Integer;
begin
  if not TFile.Exists(pPath) then
  begin
    Writeln(ErrOutput, 'repo ', pSub, ': the repository does not exist: ', pPath);
    Exit(EXIT_FAIL);
  end;
  if SameText(pSub, SUB_MIGRATE) then
    Result := RunMigrate(pPath)
  else if SameText(pSub, SUB_CHECK) then
    Result := RunCheck(pPath, pJson)
  else
    Result := EXIT_FAIL;
end;

end.
