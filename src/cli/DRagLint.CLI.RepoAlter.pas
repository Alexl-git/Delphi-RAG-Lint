unit DRagLint.CLI.RepoAlter;

{ drag-lint 1.54 -- lane TT-ALTER: `repo alter-table` (plan 2026-11-23-fr-alter-table.md). DRagLint.CLI.Repo resolves
  the repository path and dispatches here in ONE line; the verb's own flags are read from the command line (ParseArgs
  only has to accept them). A dry run unless --apply is given. }

interface

/// <summary>Runs `repo alter-table --table T --direction repo-to-db --connection "..."`.</summary>
/// <param name="pPath">The repository file (already resolved from --repo / --project); opened read-only.</param>
/// <param name="pConnection">--connection.</param>
/// <param name="pJson">--json: one JSON object on stdout.</param>
/// <returns>0 = ok (a dry run included, and an apply with nothing to do); 1 = bad arguments, no such table, a refused or
/// failed apply (the report is still printed when groups ran).</returns>
/// <remarks>
/// An apply first makes a verified backup of the database (DRagLint.CLI.RepoBackup: --backup-dir, --backup-name <name>, --verify
/// full|quick; --project names the project whose setting gives the folder); when that fails nothing is changed.
/// DRY RUN unless --apply is on the command line; --select &lt;file&gt; only chooses, it does not write (with --apply
/// it must hold the "plan &lt;hash&gt;" line of the dry run its ids come from; another plan is refused);
/// --dry-run wins over --apply. The --connection keys are checked before anything is opened. The pre-checks run in the same call, on the same connection, before any write. A
/// password of the connection string is masked in every message. Other flags: --safe-path, --rename OLD=NEW[,..],
/// --order A,B, --hook NAME.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.DispatchRepo (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: DRagLint.CLI.RepoAlter.AlterTable, DRagLint.CLI.RepoAlter.ArgsProblem, DRagLint.CLI.RepoAlter.ReadArgs, DRagLint.CLI.RepoBackup.RemoteBackupProblem, DRagLint.CLI.RepoBackup.ScrubSecrets, DRagLint.Sql.FbConnString.RequireFbConnectionSafe, Writeln</para>
/// <para>Returns: EXIT_FAIL; AlterTable(VArgs, pPath, pConnection, pJson)</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DRagLint.CLI.RepoAlter.AlterTable"/>
/// <seealso cref="DRagLint.CLI.RepoAlter.ArgsProblem"/>
/// <seealso cref="DRagLint.CLI.RepoAlter.ReadArgs"/>
/// <seealso cref="DRagLint.CLI.RepoBackup.RemoteBackupProblem"/>
/// <seealso cref="DRagLint.CLI.RepoBackup.ScrubSecrets"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRepoAlterTable(const pPath, pConnection: string; pJson: Boolean): Integer;

/// <summary>True when the command line holds --to-bytetag: `repo alter-table` then runs the E3 planner
/// (RunRepoAlterToBytetag), which reads no repository and no database.</summary>
/// <returns>True for the E3 mode.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.RunRepoVerb (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: DRagLint.CLI.RepoAlter.CommandLineFlag</para>
/// <para>Returns: CommandLineFlag('--to-bytetag')</para>
/// <seealso cref="DRagLint.CLI.RepoAlter.CommandLineFlag"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsAlterToBytetag: Boolean;

/// <summary>Runs `repo alter-table --to-bytetag --in &lt;enum-candidates.json&gt; --map "T.C[=TEnum][:CODE=BYTE,..][;..]"
/// [--select &lt;ids|all|file&gt;] --output &lt;dir&gt;` (ORM3 enum tool E3): plans the move of CHAR(1) / SMALLINT enum
/// columns to D_BYTETAG and writes alter.sql, rollback.sql and report.txt (DRagLint.FieldRepo.EnumAlter).</summary>
/// <param name="pInFile">--in: a saved `repo enum-candidates --json` file.</param>
/// <param name="pOutDir">--output: the folder for the three files (created when missing).</param>
/// <returns>0 = planned, nothing BLOCKED left out; 1 = planned, BLOCKED changes not selected; 2 = refused (bad
/// arguments, an input that is not enum-candidates/1, a column that cannot move, an unknown --select id, --apply).</returns>
/// <remarks>
/// Never runs DDL and never opens a database: --apply and --connection are refused in this mode. The
/// report is also printed on standard output. The byte of a code is the repo enum-gen ordinal ('A' = 65,
/// -1 = 255) unless --map gives another; data-losing changes (drop-old-column, a map that sends two codes to one
/// byte) are BLOCKED until their own id is in --select.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.RunRepoVerb (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: DRagLint.CLI.RepoAlter.BytetagSelect, DRagLint.CLI.RepoAlter.CommandLineFlag, DRagLint.CLI.RepoAlter.CommandLineValue, DRagLint.Core.DirWalk.CreateFolderIfMissing, DRagLint.Core.Encoding.TSourceFile.ReadAllText/1, DRagLint.Core.OutputEncoding.HasWideCharacter, DRagLint.Core.OutputEncoding.ScriptBytes, DRagLint.Core.OutputEncoding.ScriptCharsetLine, DRagLint.FieldRepo.EnumAlter.TEnumAlter.AlterScript, DRagLint.FieldRepo.EnumAlter.TEnumAlter.Plan (+6 more)</para>
/// <para>Returns: EXIT_REFUSED; VPlan.ResultCode</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.RepoAlter.BytetagSelect"/>
/// <seealso cref="DRagLint.CLI.RepoAlter.CommandLineFlag"/>
/// <seealso cref="DRagLint.CLI.RepoAlter.CommandLineValue"/>
/// <seealso cref="DRagLint.Core.DirWalk.CreateFolderIfMissing"/>
/// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRepoAlterToBytetag(const pInFile, pOutDir: string): Integer;

implementation

uses
  DRagLint.Core.CmdArgs, DRagLint.Core.DirWalk, DRagLint.Core.OutputEncoding,
  DRagLint.Core.Encoding, { TSourceFile }
  System.SysUtils,
  System.IOUtils,
  FireDAC.Comp.Client,
  DRagLint.Sql.FbConnString,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.Kinds,
  DRagLint.FieldRepo.ChangeSet,
  DRagLint.FieldRepo.DbProvider,
  DRagLint.FieldRepo.DbProviderFb,
  DRagLint.FieldRepo.Alter,
  DRagLint.FieldRepo.AlterFacts,
  DRagLint.FieldRepo.AlterApply,
  DRagLint.FieldRepo.AlterReport,
  DRagLint.FieldRepo.BreakingRows,
  DRagLint.FieldRepo.FbBackup,  // dl:ok uses-global-census@a247 -- REVIEWED 2026-11-24 INT-W2: FB_IDENTITY_SQL is the one query that names a database
  DRagLint.FieldRepo.SchemaHook,
  DRagLint.CLI.RepoBackup,
  DRagLint.FieldRepo.EnumAlter,
  DRagLint.FieldRepo.SchemaHookMicronite; // registers --hook micronite

const
  EXIT_OK = 0;
  EXIT_FAIL = 1;

type
  { What the command line asks for. }
  TAlterArgs = record
    Table: string;
    Direction: string;
    SelectFile: string;
    Hook: string;
    Apply: Boolean;
    { --max-rows: rows listed per broken rule; negative = not a number }
    MaxRows: Integer;
    Options: TFrAlterOptions;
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

function ReadArgs: TAlterArgs;
var
  VName: string;
begin
  Result := Default(TAlterArgs);
  Result.Table := CommandLineValue('--table').Trim.ToUpper;
  Result.Direction := CommandLineValue('--direction');
  Result.SelectFile := CommandLineValue('--select');
  Result.Hook := CommandLineValue('--hook');
  Result.Apply := CommandLineFlag('--apply') and not CommandLineFlag('--dry-run');
  Result.MaxRows := if CommandLineFlag('--max-rows') then StrToIntDef(CommandLineValue('--max-rows'), -1) else BREAKING_ROWS_DEFAULT;
  Result.Options.SafePath := CommandLineFlag('--safe-path');
  Result.Options.Renames := ParseRenames(CommandLineValue('--rename'));
  for VName in CommandLineValue('--order').Split([','], TStringSplitOptions.ExcludeEmpty) do
    Result.Options.Order := Result.Options.Order + [VName.Trim.ToUpper];
end;

{ '' = usable; else what is wrong with the arguments. }
function ArgsProblem(const pArgs: TAlterArgs; const pPath, pConnection: string): string;
begin
  Result := '';
  if (pArgs.Table = '') or pArgs.Table.Contains(',') then
    Result := 'give exactly one table: --table <T>'
  else if IsDatasetHome(pArgs.Table) then
    Result := pArgs.Table + ' is a dataset home (a dataset with no Firebird table, 1.67 TT-1): there is no table to alter'
  else if not SameText(pArgs.Direction, FrDirectionName(fdRepoToDb)) then
    Result := 'give the direction: --direction repo-to-db (there is no default)'
  else if pConnection = '' then
    Result := 'give --connection "Database=...;User=...;Password=..."'
  else if not TFile.Exists(pPath) then
    Result := 'the repository does not exist: ' + pPath
  else if (pArgs.SelectFile <> '') and not TFile.Exists(pArgs.SelectFile) then
    Result := 'the --select file does not exist: ' + pArgs.SelectFile
  else if pArgs.MaxRows < 0 then
    Result := '--max-rows takes a number, 0 = only count the rows that break a rule'
  else
    Result := BackupArgsProblem;
end;

function ReadRepository(const pPath, pTable: string; out pChecks: TArray<TFrTableCheck>): TFrRepoTable;
var
  VRepo: TFDConnection;
begin
  VRepo := OpenRepository(pPath, True);
  try
    Result := ReadRepoTable(VRepo, pTable);
    pChecks := ReadRepoChecks(VRepo, pTable);
  finally
    VRepo.Free;
  end;
end;

{ Ids are positions in one plan: a file written for another one could name a drop instead of an add. So the file says
  which plan it means. Returns the remaining lines. }
function SelectLines(const pPlan: TFrAlterPlan; const pSelectFile: string; pApply: Boolean): TArray<string>;
var
  VLine, VPlan: string;
begin
  Result := nil;
  VPlan := '';
  for VLine in TSourceFile.ReadAllLines(pSelectFile) do
    if VLine.TrimLeft.StartsWith(PLAN_PREFIX, True) then
      VPlan := Trim(Copy(VLine.TrimLeft, Length(PLAN_PREFIX) + 1, MaxInt))
    else
      Result := Result + [VLine];
  if pApply and (VPlan = '') then
    raise EFrAlterRefused.Create('the --select file needs the line "plan <hash>" the dry run printed: nothing applied');
  if (VPlan <> '') and not SameText(VPlan, pPlan.Hash) then
    raise EFrAlterRefused.Create('the plan changed since the --select file was written: nothing applied, make a new dry run');
end;

function ChosenIds(const pPlan: TFrAlterPlan; const pSelectFile: string; pApply: Boolean): TArray<Integer>;
var
  VChange: TFrChange;
begin
  if pSelectFile <> '' then
    Exit(SelectAlterIds(pPlan, SelectLines(pPlan, pSelectFile, pApply)));
  Result := nil;
  for VChange in pPlan.ChangeSet.Changes do
    if VChange.Checked and (VChange.Blocked = '') then
      Result := Result + [VChange.Id];
end;

procedure PrintReport(const pReport: TFrAlterReport; pJson: Boolean);
var
  VLine: string;
begin
  if pJson then
    Writeln(RenderAlterJson(pReport))
  else
    for VLine in RenderAlterText(pReport) do
      Writeln(VLine);
end;

procedure ScrubOutcome(var pOutcome: TFrAlterOutcome; const pConnection: string);
var
  VI: Integer;
begin
  for VI := 0 to High(pOutcome.Groups) do
    pOutcome.Groups[VI].Error := ScrubSecrets(pOutcome.Groups[VI].Error, pConnection);
  for VI := 0 to High(pOutcome.Problems) do
    pOutcome.Problems[VI] := ScrubSecrets(pOutcome.Problems[VI], pConnection);
end;

function AlterTable(const pArgs: TAlterArgs; const pPath, pConnection: string; pJson: Boolean): Integer;
var
  VRepo: TFrRepoTable;
  VProvider: IFrDbProvider;
  VHook: IFrSchemaHook;
  VTicket: TFrPrecheckTicket;
  VReport: TFrAlterReport;
  VIds: TArray<Integer>;
  VLine: string;
  VLive: TFrTableFacts;
  VChecks: TArray<TFrTableCheck>;
  VReader: IFrRowReader;
begin
  Result := EXIT_OK;
  VReport := Default(TFrAlterReport);
  VHook := SchemaHook(pArgs.Hook);
  VRepo := ReadRepository(pPath, pArgs.Table, VChecks);
  VProvider := OpenFirebirdProvider(pConnection);
  VLive := VProvider.ReadTable(pArgs.Table);
  VReport.Plan := PlanAlter(VRepo, VLive, pArgs.Options, VProvider.Dialect);
  VReport.Plan.DatabaseName := VProvider.DatabaseName;
  VReport.HookName := VHook.Name;
  VReport.RepoPath := pPath;
  VReport.SchemaReadAtUtc := VRepo.SchemaReadAtUtc;
  VReport.SchemaDatabase := VRepo.SchemaDatabase;
  VReport.DryRun := not pArgs.Apply;
  ApplySchemaHook(VHook, VProvider.Dialect, VReport.Plan);
  if Supports(VProvider, IFrRowReader, VReader) then
    VReport.Breaking := FindBreakingRows(VReader, VProvider.Dialect, VRepo, VChecks, VLive, VReport.Plan, pArgs.MaxRows);
  VTicket := RunPrechecks(VProvider, VReport.Plan);
  if not SameText(VRepo.SchemaDatabase, VReport.Plan.DatabaseName) then
    VReport.Plan.Notes := VReport.Plan.Notes + [Format('the repository schema was read from another database: %s', [VRepo.SchemaDatabase])];
  { the selection is resolved in a dry run too: a bad --select file must not wait for --apply to be found }
  VIds := ChosenIds(VReport.Plan, pArgs.SelectFile, pArgs.Apply);
  if pArgs.Apply then
  begin
    try
      VReport.Outcome := ApplyAlterPlan(VProvider, VReport.Plan, VTicket, VIds,
        procedure
        begin
          VReport.Backup := BackupBeforeApply(pConnection, pArgs.Table, VProvider.ReadScalar(FB_IDENTITY_SQL));
        end);
    except
      { refused after the backup was made (the table changed meanwhile): there is no report, the file is named here }
      if VReport.Backup.FileName <> '' then
        for VLine in RenderBackupText(VReport.Backup) do
          Writeln(ErrOutput, VLine);
      raise;
    end;
    ScrubOutcome(VReport.Outcome, pConnection);
    VReport.HasOutcome := True;
    Result := if VReport.Outcome.Success then EXIT_OK else EXIT_FAIL;
  end;
  PrintReport(VReport, pJson);
  { owner Q-ALTER-3 = B: the ORM units that the alter outdated, as a dry run; never changes the result }
  if pArgs.Apply and VReport.HasOutcome then
    for VLine in MicroniteOrmFollowUp(pArgs.Hook, VReport.Outcome.Success, pPath, pArgs.Table, CommandLineValue('--code-dir'),
      CommandLineValue('--server-dir'), CommandLineValue('--client-dir')) do
      if pJson then Writeln(ErrOutput, VLine) else Writeln(VLine);
end;

function RunRepoAlterTable(const pPath, pConnection: string; pJson: Boolean): Integer;
var
  VArgs: TAlterArgs;
  VProblem: string;
begin
  Result := EXIT_FAIL;
  try
    VArgs := ReadArgs;
    VProblem := ArgsProblem(VArgs, pPath, pConnection);
    if VProblem <> '' then
      Writeln(ErrOutput, 'repo alter-table: ', VProblem)
    else
    begin
      RequireFbConnectionSafe(pConnection);
      { found before anything is opened }
      VProblem := if VArgs.Apply then RemoteBackupProblem(pConnection) else '';
      if VProblem <> '' then
        Writeln(ErrOutput, 'repo alter-table: ', ScrubSecrets(VProblem, pConnection))
      else
        Result := AlterTable(VArgs, pPath, pConnection, pJson);
    end;
  except
    on E: Exception do
      Writeln(ErrOutput, 'repo alter-table: ', ScrubSecrets(E.Message, pConnection));
  end;
end;

function IsAlterToBytetag: Boolean;
begin
  Result:= CommandLineFlag('--to-bytetag');
end;

{ --select: a file of ids (one per line) when such a file exists, else the comma list itself; '' = all. }
function BytetagSelect: string;
var
  VValue: string;
begin
  VValue:= CommandLineValue('--select');
  if (VValue <> '') and TFile.Exists(VValue) then
    VValue:= string.Join(',', TSourceFile.ReadAllLines(VValue));
  Result:= VValue;
end;


function RunRepoAlterToBytetag(const pInFile, pOutDir: string): Integer;
const
  EXIT_REFUSED = 2;
  TAG = 'repo alter-table --to-bytetag: ';
var
  VPlan: TEnumAlterPlan;
  VDir, VAlter, VRollback: string;
begin
  Result:= EXIT_REFUSED;
  if CommandLineFlag('--apply') or (CommandLineValue('--connection') <> '') then
    Writeln(ErrOutput, TAG, 'never runs DDL and opens no database: drop --apply / --connection, review alter.sql and run it with isql')
  else if (pInFile = '') or not TFile.Exists(pInFile) then
    Writeln(ErrOutput, TAG, 'give --in <file>: a saved repo enum-candidates --json file', if pInFile = '' then '' else ' (not found: ' + pInFile + ')')
  else if pOutDir = '' then
    Writeln(ErrOutput, TAG, 'give --output <folder> for alter.sql, rollback.sql and report.txt')
  else
    try
      VPlan:= TEnumAlter.Plan(TSourceFile.ReadAllText(pInFile), CommandLineValue('--map'), BytetagSelect);
      VDir:= ExpandFileName(pOutDir);
      CreateFolderIfMissing(VDir);
      TFile.WriteAllBytes(TPath.Combine(VDir, 'report.txt'), ScriptBytes(TEnumAlter.Report(VPlan)));
      Write(TEnumAlter.Report(VPlan));
      if VPlan.Refusals <> nil then
      begin
        { REVFIX-165: a plan with refusals covers only the passing columns -- no script a reviewer could run by mistake }
        Writeln(ErrOutput, TAG, 'refused: alter.sql and rollback.sql were NOT written (only report.txt); fix the refusals and run again');
        Exit(EXIT_REFUSED);
      end;
      VAlter:= TEnumAlter.AlterScript(VPlan);
      VRollback:= TEnumAlter.RollbackScript(VPlan);
      if HasWideCharacter(VAlter + VRollback) then
        Writeln(ErrOutput, TAG, 'note: a name holds a character above 127; the scripts are UTF-8 without a byte order mark, run them with isql -ch UTF8');
      { both files are staged first, then moved: a failure while writing leaves no alter/rollback pair that disagrees }
      TFile.WriteAllBytes(TPath.Combine(VDir, 'alter.sql.tmp'), ScriptBytes(ScriptCharsetLine(VAlter) + VAlter));
      TFile.WriteAllBytes(TPath.Combine(VDir, 'rollback.sql.tmp'), ScriptBytes(ScriptCharsetLine(VRollback) + VRollback));
      TFile.Copy(TPath.Combine(VDir, 'alter.sql.tmp'), TPath.Combine(VDir, 'alter.sql'), True);
      TFile.Copy(TPath.Combine(VDir, 'rollback.sql.tmp'), TPath.Combine(VDir, 'rollback.sql'), True);
      TFile.Delete(TPath.Combine(VDir, 'alter.sql.tmp'));  // dl:ok stat-gated-destructive@396b -- REVIEWED 2026-12-03 REVFIX-165: deletes the staging file this call wrote two lines above; a failed stat only leaves a stray .tmp beside the finished script
      TFile.Delete(TPath.Combine(VDir, 'rollback.sql.tmp'));
      Writeln('written: ', TPath.Combine(VDir, 'alter.sql'), ', rollback.sql, report.txt');
      Result:= VPlan.ResultCode;
    except
      on E: Exception do
        Writeln(ErrOutput, TAG, E.Message);
    end;
end;

end.
