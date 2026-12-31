unit DRagLint.CLI.RepoSchema;

{ drag-lint 1.53 -- lane FR-SCHEMA: `repo seed-fb` and `repo refresh-schema` as a change-set producer
  (design 2026-11-22-field-repository-v2-design.md sections 3 and 5). DRagLint.CLI.Repo resolves the repository
  path and dispatches here in ONE line; the flags (--apply, --select, --ddl, --json) are read from the command line
  (ParseArgs only has to accept them). Firebird is only READ. }

interface

/// <summary>True for the sub-verbs this unit runs: seed-fb, refresh-schema.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True when RunRepoSchemaVerb handles it.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.DispatchRepo (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: System.StrUtils.MatchText</para>
/// <para>Returns: MatchText(pSub, [SUB_SEED, SUB_REFRESH])</para>
/// <seealso cref="System.StrUtils.MatchText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsRepoSchemaSub(const pSub: string): Boolean;

/// <summary>Runs `repo seed-fb` or `repo refresh-schema`: reads the schema, prints the change set, writes on request.</summary>
/// <param name="pSub">seed-fb or refresh-schema.</param>
/// <param name="pPath">The repository file (already resolved from --repo / --project).</param>
/// <param name="pConnection">--connection (live Firebird, read only); '' when --ddl is used.</param>
/// <param name="pJson">--json: print the change set as JSON instead of text.</param>
/// <returns>0 = ok (a dry run included); 1 = no source, both sources, a missing repository, a failed read or apply.</returns>
/// <exception cref="ERepoError">Not raised: every failure is printed on stderr and returned as 1.</exception>
/// <remarks>
/// The default is a DRY RUN: the change set is printed and no byte of the repository changes. `--apply`
/// writes the checked changes; `--select &lt;file&gt;` writes exactly the ids the file names (it replaces the default
/// checks, so it is how a vanished row is deleted). A connection string's password never reaches the output, not even
/// inside a driver error message. seed-fb on a missing repository creates it, but only when a write is requested.
/// 2.6: the none records of a --ddl script (an INSERT whose key is 0 or 'N/A') are printed, and kept with --apply; a saved
/// record the script does not have stays. 2.12: refresh-schema also says per column what changed, with the types as SQL writes them
/// (ColumnChangeLines); with --json on stderr, like the warnings.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.DispatchRepo (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: DRagLint.CLI.RepoSchema.CommandLineFlag, DRagLint.CLI.RepoSchema.CommandLineValue, DRagLint.CLI.RepoSchema.CommandLineValues, DRagLint.CLI.RepoSchema.ReadModel, DRagLint.CLI.RepoSchema.ScrubSecrets, DRagLint.CLI.RepoSchema.SyncOnRepo, Writeln</para>
/// <para>Returns: EXIT_FAIL; SyncOnRepo(pSub, pPath, VModel, (CommandLineFlag('--apply') or (VSelect &lt;&gt; '')) and not CommandLineFlag('--dry-run'), pJson, VSelect, VExtras); EXIT_BAD_SELECT</para>
/// <para>Catches: EFrChangeSetError (swallowed); Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.RepoSchema.CommandLineFlag"/>
/// <seealso cref="DRagLint.CLI.RepoSchema.CommandLineValue"/>
/// <seealso cref="DRagLint.CLI.RepoSchema.CommandLineValues"/>
/// <seealso cref="DRagLint.CLI.RepoSchema.ReadModel"/>
/// <seealso cref="DRagLint.CLI.RepoSchema.ScrubSecrets"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRepoSchemaVerb(const pSub, pPath, pConnection: string; pJson: Boolean): Integer;

implementation

uses
  DRagLint.Core.CmdArgs, DRagLint.Core.Encoding, { TSourceFile }
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.DateUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.ChangeSet,
  DRagLint.FieldRepo.ColumnChanges,
  DRagLint.FieldRepo.SchemaSeed,
  DRagLint.FieldRepo.FbSchemaRead,
  DRagLint.FieldRepo.FbDdl,
  DRagLint.FieldRepo.FbImport,
  DRagLint.FieldRepo.NameSuggest,
  DRagLint.FieldRepo.NoneRecord;

const
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_BAD_SELECT = 2;
  SUB_SEED = 'seed-fb';
  SUB_REFRESH = 'refresh-schema';
  MASK = '***';
  SECRET_KEYS: array[0..1] of string = ('Password', 'Pwd');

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

{ the values of an option that may be given more than once, joined with ';' in command line order }
function CommandLineValues(const pFlag: string): string;
var
  VI: Integer;
  Values: TArray<string>;
begin
  Values := nil;
  VI := 1;
  while VI < ParamCount do
  begin
    if SameText(ParamStr(VI), pFlag) then
    begin
      Inc(VI);
      Values := Values + [ParamStr(VI)];
    end;
    Inc(VI);
  end;
  Result := string.Join(';', Values);
end;

function IsRepoSchemaSub(const pSub: string): Boolean;
begin
  Result := MatchText(pSub, [SUB_SEED, SUB_REFRESH]);
end;

{ Every password value of the connection string, replaced by MASK in pText. }
function ScrubSecrets(const pText, pConnection: string): string;
var
  VPair, VKey, VValue: string;
  VEq: Integer;
begin
  Result := pText;
  for VPair in pConnection.Split([';'], TStringSplitOptions.ExcludeEmpty) do
  begin
    VEq := Pos('=', VPair);
    if VEq <= 1 then
      Continue;
    VKey := Trim(Copy(VPair, 1, VEq - 1));
    VValue := Trim(Copy(VPair, VEq + 1, MaxInt));
    if (VValue <> '') and MatchText(VKey, SECRET_KEYS) then
      Result := StringReplace(Result, VValue, MASK, [rfReplaceAll, rfIgnoreCase]);
  end;
end;

type
  { what a --ddl script gives beside the schema; empty for a database, which is not asked for rows }
  TScriptExtras = record
    { the DDL statements the subset parser did not know }
    Warnings: TArray<string>;
    NoneRecords: TArray<TNoneRecord>;
  end;

{ The schema from --ddl or --connection. }
function ReadModel(const pConnection, pDdl: string; out pExtras: TScriptExtras): TFbSchemaModel;
var
  VDdl: TFbDdlResult;
  VUnknown: TFbDdlUnknown;
  VFb: TFDConnection;
  VSources: TFbSchemaSources;
  VDatabase: string;
begin
  pExtras := Default(TScriptExtras);
  if pDdl <> '' then
  begin
    VDdl := ReadDdlFiles(pDdl.Split([';'], TStringSplitOptions.ExcludeEmpty));
    for VUnknown in VDdl.Unknown do
      pExtras.Warnings := pExtras.Warnings + [Format('unknown statement %s(%d): %s', [VUnknown.FileName, VUnknown.Line, VUnknown.Text])];
    pExtras.NoneRecords := VDdl.NoneRecords;
    Exit(VDdl.Model);
  end;
  VFb := OpenSourceConnection(pConnection, VDatabase);
  try
    VSources := OpenFbSchemaSources(VFb);
    try
      Result := ReadSchemaModel(VSources, 'live', DatabaseOfConnection(pConnection));
    finally
      FreeFbSchemaSources(VSources);
    end;
  finally
    VFb.Free;
  end;
end;

function ChosenChanges(const pSet: TFrChangeSet; const pSelectFile: string): TArray<TFrChange>;
var
  VChange: TFrChange;
begin
  if pSelectFile <> '' then
    Exit(SelectChanges(pSet, TSourceFile.ReadAllLines(pSelectFile)));
  Result := nil;
  for VChange in pSet.Changes do
    if VChange.Checked and (VChange.Blocked = '') then
      Result := Result + [VChange];
end;

{ Writes a progress line: stdout normally, stderr under --json so that stdout stays ONE JSON document. }
procedure Say(pJson: Boolean; const pText: string);
begin
  if pJson then
    Writeln(ErrOutput, pText)
  else
    Writeln(pText);
end;

procedure PrintApplied(const pRes: TSchemaApplyResult; pSeed, pJson: Boolean);
var
  VLine: string;
begin
  for VLine in pRes.Log do
    Say(pJson, VLine);
  Say(pJson, Format('applied: %d changes%s', [pRes.Applied, IfThen(pSeed, ' (seed)', '')]));
  Say(pJson, Format('datasets inserted: %d, updated: %d, skipped: %d',
    [pRes.DatasetsInserted, pRes.DatasetsUpdated, pRes.DatasetsSkipped]));
  for VLine in pRes.Warnings do
    Say(pJson, 'warning: ' + VLine);
end;

{ --apply keeps the none records of the script; a --select file names schema changes only }
procedure KeepNoneRecords(pRepo: TFDConnection; const pNone: TArray<TNoneRecord>; const pSelectFile: string; pJson: Boolean);
begin
  if pNone = nil then
    Exit;
  if pSelectFile <> '' then
    Say(pJson, 'none records: not written (--select names schema changes only; use --apply)')
  else
  begin
    SaveNoneRecords(pRepo, pNone);
    Say(pJson, Format('none records kept: %d', [Length(pNone)]));
  end;
end;

function SyncOnRepo(const pSub, pPath: string; const pModel: TFbSchemaModel; pWrite, pJson: Boolean;
  const pSelectFile: string; const pExtras: TScriptExtras): Integer;
var
  VRepo: TFDConnection;
  VMode: TSchemaSeedMode;
  VSet: TFrChangeSet;
  VWarn: TArray<string>;
  VChosen: TArray<TFrChange>;
  VRes: TSchemaApplyResult;
  VLine: string;
begin
  VMode := if SameText(pSub, SUB_SEED) then ssmSeed else ssmRefresh;
  if (not TFile.Exists(pPath)) and (not pWrite) then
  begin
    Writeln(ErrOutput, 'repo ', pSub, ': the repository does not exist (run repo init first): ', pPath);
    Exit(EXIT_FAIL);
  end;
  if (VMode = ssmRefresh) and (not TFile.Exists(pPath)) then
  begin
    Writeln(ErrOutput, 'repo ', pSub, ': the repository does not exist: ', pPath);
    Exit(EXIT_FAIL);
  end;
  if not TFile.Exists(pPath) then
    CreateRepository(pPath);
  VRepo := OpenRepository(pPath, not pWrite);
  try
    VSet := PlanSchemaChanges(VRepo, pModel, VMode, VWarn);
    if pJson then
      Writeln(RenderChangeSetJson(VSet))
    else
      for VLine in RenderChangeSetText(VSet) do
        Writeln(VLine);
    if pWrite then
      VChosen := ChosenChanges(VSet, pSelectFile);
    if VMode = ssmRefresh then
      for VLine in ColumnChangeLines(VRepo, pModel, VSet.Changes, pWrite, VChosen) do
        Say(pJson, VLine);
    for VLine in pExtras.Warnings + VWarn do
      Say(pJson, 'warning: ' + VLine);
    for var VNone: TNoneRecord in pExtras.NoneRecords do
      Say(pJson, Format('none record %s: %s', [VNone.Table, VNone.Text]));
    if not pWrite then
    begin
      Say(pJson, 'dry run: nothing written (add --apply, or --select <file>, to write)');
      Exit(EXIT_OK);
    end;
    VRes := ApplySchemaChanges(VRepo, pModel, VMode, VChosen, TTimeZone.Local.ToUniversalTime(Now));
    if (VMode = ssmSeed) and (pModel.Source = 'live') then
      SetRepoMeta(VRepo, 'source_database', pModel.Database);
    PrintApplied(VRes, VMode = ssmSeed, pJson);
    VLine := NameSuggestionHint(VRepo, VChosen); { 2.14 SUGGEST315 }
    if VLine <> '' then
      Say(pJson, VLine);
    KeepNoneRecords(VRepo, pExtras.NoneRecords, pSelectFile, pJson);
  finally
    VRepo.Free;
  end;
  Result := EXIT_OK;
end;

function RunRepoSchemaVerb(const pSub, pPath, pConnection: string; pJson: Boolean): Integer;
var
  VDdl, VSelect: string;
  VModel: TFbSchemaModel;
  VExtras: TScriptExtras;
begin
  VDdl := CommandLineValues('--ddl');
  VSelect := CommandLineValue('--select');
  if (pConnection = '') = (VDdl = '') then
  begin
    Writeln(ErrOutput, 'repo ', pSub, ': give exactly one source: --connection "Database=...;User=...;Password=..." or --ddl <file.sql>[;...]');
    Exit(EXIT_FAIL);
  end;
  if (VSelect <> '') and (not TFile.Exists(VSelect)) then
  begin
    Writeln(ErrOutput, 'repo ', pSub, ': the --select file does not exist: ', VSelect);
    Exit(EXIT_FAIL);
  end;
  try
    VModel := ReadModel(pConnection, VDdl, VExtras);
    Result := SyncOnRepo(pSub, pPath, VModel, (CommandLineFlag('--apply') or (VSelect <> '')) and not CommandLineFlag('--dry-run'), pJson, VSelect, VExtras);
  except
    on E: EFrChangeSetError do
    begin
      { a --select file naming an unknown or blocked change id: exit 2, nothing applied (field repository v2 design) }
      Writeln(ErrOutput, 'repo ', pSub, ': --select: ', E.Message);
      Result := EXIT_BAD_SELECT;
    end;
    on E: Exception do
    begin
      Writeln(ErrOutput, 'repo ', pSub, ': ', ScrubSecrets(E.Message, pConnection));
      Result := EXIT_FAIL;
    end;
  end;
end;

end.
