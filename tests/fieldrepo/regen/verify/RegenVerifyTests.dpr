program RegenVerifyTests;

{$APPTYPE CONSOLE}

{ drag-lint 1.64 lane RG-A -- console tests of regen-verify (SPEC-db-regeneration section 6, runner
  run_fieldrepo_regen_verify of section 8) and of a regeneration plan built against a live source.
  V = the pure comparison (DRagLint.FieldRepo.RegenVerify): facts diff, rows / content / generator / constraint
  findings, the --for-swap backup rule, the swap card.
  F = live, on a private embedded Firebird 4 (folder in DL_TEST_FB_EMBED): a SOURCE file from source.sql, a plan
  from its live schema (the repository = the source, as right after refresh-schema), a TARGET built by THIS test from
  the plan files (a minimal stand-in for regen-build, which is RG-PUMP's), regen-verify = 0 findings; then the
  positive controls of spec 6.7 on copies of the target -- a changed row, a dropped index, a dropped trigger, a lower
  generator -- each must FAIL; refusals; the source unchanged. Output: PASS / FAIL / SKIP lines, then
  "SUMMARY pass=N fail=M"; exit 0 only when fail=0. }

uses
  DRagLint.Core.DirWalk in '..\..\..\..\src\core\DRagLint.Core.DirWalk.pas',
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.DateUtils,
  FireDAC.Stan.Intf,
  FireDAC.Stan.Option,
  FireDAC.Stan.Error,
  FireDAC.UI.Intf,
  FireDAC.Phys.Intf,
  FireDAC.Stan.Def,
  FireDAC.Stan.Pool,
  FireDAC.Stan.Async,
  FireDAC.Phys,
  FireDAC.Phys.FB,
  FireDAC.Phys.FBDef,
  FireDAC.Phys.IBBase,
  FireDAC.Phys.SQLite,
  FireDAC.Phys.SQLiteDef,
  FireDAC.Stan.ExprFuncs,
  FireDAC.ConsoleUI.Wait,
  FireDAC.Stan.Param,
  FireDAC.DatS,
  FireDAC.DApt.Intf,
  FireDAC.DApt,
  FireDAC.Comp.DataSet,
  FireDAC.Comp.Client,
  DRagLint.Sql.WideBind in '..\..\..\..\src\sql\DRagLint.Sql.WideBind.pas',
  DRagLint.FieldRepo.Schema in '..\..\..\..\src\sql\DRagLint.FieldRepo.Schema.pas',
  DRagLint.FieldRepo.ChangeSet in '..\..\..\..\src\sql\DRagLint.FieldRepo.ChangeSet.pas',
  DRagLint.FieldRepo.DomainBind in '..\..\..\..\src\sql\DRagLint.FieldRepo.DomainBind.pas',
  DRagLint.FieldRepo.SchemaSeed in '..\..\..\..\src\sql\DRagLint.FieldRepo.SchemaSeed.pas',
  DRagLint.FieldRepo.FbSchemaRead in '..\..\..\..\src\sql\DRagLint.FieldRepo.FbSchemaRead.pas',
  DRagLint.FieldRepo.BackupManifest in '..\..\..\..\src\sql\DRagLint.FieldRepo.BackupManifest.pas',
  DRagLint.FieldRepo.RegenProc in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenProc.pas',
  DRagLint.FieldRepo.RegenProcFb in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenProcFb.pas',
  DRagLint.FieldRepo.RegenSql in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenSql.pas',
  DRagLint.FieldRepo.RegenPlan in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenPlan.pas',
  DRagLint.FieldRepo.RegenVerify in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenVerify.pas',
  DRagLint.FieldRepo.RegenVerifyFb in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenVerifyFb.pas',
  DRagLint.CLI.RepoRegen in '..\..\..\..\src\cli\DRagLint.CLI.RepoRegen.pas',
  DRagLint.Core.JsonFile in '..\..\..\..\src\core\DRagLint.Core.JsonFile.pas',
  DRagLint.Core.Model in '..\..\..\..\src\core\DRagLint.Core.Model.pas',
  DRagLint.PipeMod.CsvText in '..\..\..\..\src\pipemod\DRagLint.PipeMod.CsvText.pas',
  DRagLint.PipeMod.Driver in '..\..\..\..\src\pipemod\DRagLint.PipeMod.Driver.pas',
  DRagLint.PipeMod.ModuleMain in '..\..\..\..\src\pipemod\DRagLint.PipeMod.ModuleMain.pas',
  DRagLint.PipeMod.Protocol in '..\..\..\..\src\pipemod\DRagLint.PipeMod.Protocol.pas',
  DRagLint.PipeMod.Wire in '..\..\..\..\src\pipemod\DRagLint.PipeMod.Wire.pas',
  DRagLint.FieldRepo.DbProvider in '..\..\..\..\src\sql\DRagLint.FieldRepo.DbProvider.pas',
  DRagLint.FieldRepo.DbProviderFb in '..\..\..\..\src\sql\DRagLint.FieldRepo.DbProviderFb.pas',
  DRagLint.FieldRepo.FbImport in '..\..\..\..\src\sql\DRagLint.FieldRepo.FbImport.pas',
  DRagLint.FieldRepo.FbTypes in '..\..\..\..\src\sql\DRagLint.FieldRepo.FbTypes.pas',
  DRagLint.FieldRepo.Kinds in '..\..\..\..\src\sql\DRagLint.FieldRepo.Kinds.pas',
  DRagLint.FieldRepo.NoneRecord in '..\..\..\..\src\sql\DRagLint.FieldRepo.NoneRecord.pas',
  DRagLint.FieldRepo.RegenBuild in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenBuild.pas',
  DRagLint.FieldRepo.RegenBuildFb in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenBuildFb.pas',
  DRagLint.FieldRepo.RegenDdl in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenDdl.pas',
  DRagLint.FieldRepo.RegenRepoRead in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenRepoRead.pas',
  DRagLint.PipeMod.RegenAdapter in '..\..\..\..\src\sql\DRagLint.PipeMod.RegenAdapter.pas',
  DRagLint.Sql.FbConnString in '..\..\..\..\src\sql\DRagLint.Sql.FbConnString.pas',
  DRagLint.Core.CmdArgs in '..\..\..\..\src\core\DRagLint.Core.CmdArgs.pas',
  DRagLint.Core.PageHint in '..\..\..\..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\..\..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\..\..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FormText in '..\..\..\..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.Core.OutputEncoding in '..\..\..\..\src\core\DRagLint.Core.OutputEncoding.pas',
  DRagLint.Core.ThreadEnd in '..\..\..\..\src\core\DRagLint.Core.ThreadEnd.pas';

const
  FACTS_A = 'COLUMN T.A'#9'pos=0 type=INTEGER'#13#10'INDEX I1'#9'table=T'#13#10;
  SEQ_SOURCE = 12;
  SEQ_LOWER = 3;

var
  GPass, GFail: Integer;
  GDir: string;
  GFbLink: TFDPhysFBDriverLink;

procedure Check(const pName: string; pOk: Boolean; const pDetail: string = '');
begin
  if pOk then
  begin
    Inc(GPass);
    Writeln('PASS ', pName);
  end
  else
  begin
    Inc(GFail);
    Writeln('FAIL ', pName, (if pDetail = '' then '' else ' -- ' + pDetail));
  end;
end;

function Raises(const pProc: TProc; const pText: string): Boolean;
begin
  Result := False;
  try
    pProc();
  except
    on E: Exception do
      Result := (pText = '') or E.Message.Contains(pText);
  end;
end;

function ItemsText(const pItems: TArray<TRgVerifyItem>): string;
var
  vItem: TRgVerifyItem;
begin
  Result := '';
  for vItem in pItems do
    Result := Result + VerifyItemText(vItem) + ' | ';
end;

function HasKind(const pItems: TArray<TRgVerifyItem>; pKind: TRgVerifyKind; const pKey: string): Boolean;
var
  vItem: TRgVerifyItem;
begin
  Result := False;
  for vItem in pItems do
    if (vItem.Kind = pKind) and vItem.Key.Contains(pKey) then
      Exit(True);
end;

{ ---- V: pure -------------------------------------------------------------------------------------------------------- }

function Data(const pTable: string; pRows: Int64; const pDigest: string): TRgTableData;
begin
  Result.Table := pTable;
  Result.Rows := pRows;
  Result.Digest := pDigest;
end;

function Seq(const pName: string; pValue: Int64): TRgSequenceValue;
begin
  Result.Name := pName;
  Result.Value := pValue;
end;

function Load(const pTable, pFrom: string): TRgLoadEntry;
begin
  Result.Table := pTable;
  Result.From := pFrom;
end;

procedure TestPure;
var
  vSrc, vTgt: TRgDbFacts;
  vItems: TArray<TRgVerifyItem>;
  vLoads: TArray<TRgLoadEntry>;
  vEntry: TFrBackupEntry;
  vNow: TDateTime;
begin
  Check('V1 equal facts: no finding', Length(CompareSchemaFacts(FACTS_A, FACTS_A)) = 0);
  vItems := CompareSchemaFacts(FACTS_A, 'COLUMN T.A'#9'pos=0 type=BIGINT'#13#10);
  Check('V2 a changed column and a missing index are both found', HasKind(vItems, rvkSchema, 'COLUMN T.A')
    and HasKind(vItems, rvkSchema, 'INDEX I1') and (Length(vItems) = 2), ItemsText(vItems));
  Check('V3 an extra key is found', Length(CompareSchemaFacts(FACTS_A, FACTS_A + 'INDEX I2'#9'x'#13#10)) = 1);

  vSrc := Default(TRgDbFacts);
  vTgt := Default(TRgDbFacts);
  vSrc.Data := [Data('A', 2, 'aa'), Data('B', 2, 'bb'), Data('C', 1, 'cc')];
  vTgt.Data := [Data('A', 2, 'aa'), Data('B', 2, 'XX'), Data('C', 0, ''), Data('E', 1, 'ee'), Data('S', 9, 'ss')];
  vSrc.Sequences := [Seq('G1', 10), Seq('G2', 5), Seq('G3', 1)];
  vTgt.Sequences := [Seq('G1', 10), Seq('G2', 4)];
  vTgt.InactiveKeyIndices := ['RDB$PRIMARY9'];
  vLoads := [Load('A', RG_FROM_SOURCE), Load('B', RG_FROM_SOURCE), Load('C', RG_FROM_SOURCE), Load('E', RG_FROM_EMPTY),
    Load('S', RG_FROM_SEED), Load('M', RG_FROM_SOURCE)];
  vItems := VerifyAgainstPlan('', vLoads, vSrc, vTgt);
  Check('V4 same rows and digest: no finding for A', not HasKind(vItems, rvkRows, 'A') and not HasKind(vItems, rvkContent, 'A'), ItemsText(vItems));
  Check('V5 content digest differs: B', HasKind(vItems, rvkContent, 'B'), ItemsText(vItems));
  Check('V6 row count differs: C', HasKind(vItems, rvkRows, 'C'), ItemsText(vItems));
  Check('V7 an empty-start table holding rows: E', HasKind(vItems, rvkRows, 'E'), ItemsText(vItems));
  Check('V8 a seed table is not compared: S', not HasKind(vItems, rvkRows, 'S'), ItemsText(vItems));
  Check('V9 a table missing in the target: M', HasKind(vItems, rvkRows, 'M'), ItemsText(vItems));
  Check('V10 a lower and a missing generator', HasKind(vItems, rvkGenerator, 'G2') and HasKind(vItems, rvkGenerator, 'G3')
    and not HasKind(vItems, rvkGenerator, 'G1'), ItemsText(vItems));
  Check('V11 an inactive key index', HasKind(vItems, rvkConstraint, 'RDB$PRIMARY9'), ItemsText(vItems));
  Check('V12 a finding reads as one line', VerifyItemText(vItems[0]).Contains(': '), VerifyItemText(vItems[0]));

  vNow := TTimeZone.Local.ToUniversalTime(Now);
  vEntry := Default(TFrBackupEntry);
  vEntry.Database := 'C:\db\src.fdb';
  vEntry.Verified := fbvFull;
  vEntry.CreatedUtc := vNow;
  Check('V13 a verified backup newer than the last write covers the source', BackupCoversSource([vEntry], 'c:\DB\src.fdb', IncHour(vNow, -1)));
  Check('V14 an older backup does not', not BackupCoversSource([vEntry], 'C:\db\src.fdb', IncHour(vNow, 1)));
  vEntry.Verified := fbvFailed;
  Check('V15 a failed backup does not', not BackupCoversSource([vEntry], 'C:\db\src.fdb', IncHour(vNow, -1)));
  vEntry.Verified := fbvQuick;
  Check('V16 another database does not', not BackupCoversSource([vEntry], 'C:\db\other.fdb', IncHour(vNow, -1)));
  Check('V17 the swap card: shutdown, two renames, online, rollback',
    string.Join(#10, SwapCard('C:\db\src.fdb', 'C:\db\new.fdb', '20261202-1800')).Contains('gfix -shut full -force 0 "C:\db\src.fdb"')
    and string.Join(#10, SwapCard('C:\db\src.fdb', 'C:\db\new.fdb', '20261202-1800')).Contains('src.pre-regen-20261202-1800.fdb')
    and string.Join(#10, SwapCard('C:\db\src.fdb', 'C:\db\new.fdb', '20261202-1800')).Contains('ROLLBACK'));
  Check('V18 the load map of a plan parses', (Length(ParseLoadMap('{"tables": [{"table": "T", "from": "seed"}]}')) = 1)
    and (ParseLoadMap('{"tables": [{"table": "T", "from": "seed"}]}')[0].From = RG_FROM_SEED));
end;

{ ---- F: live -------------------------------------------------------------------------------------------------------- }

function ScratchConn(const pFile: string): string;
begin
  Result := 'DriverID=FB;Database=' + pFile + ';User_Name=SYSDBA;Password=unused';
end;

function OpenConn(const pFile: string; pCreate: Boolean): TFDConnection;
begin
  Result := TFDConnection.Create(nil);
  Result.LoginPrompt := False;
  Result.Params.Text := StringReplace(ScratchConn(pFile), ';', sLineBreak, [rfReplaceAll]) + sLineBreak + 'CharacterSet=UTF8' +
    (if pCreate then sLineBreak + 'OpenMode=Create' + sLineBreak + 'PageSize=8192' + sLineBreak + 'SQLDialect=3' else '');
  Result.ResourceOptions.MacroCreate := False;
  Result.ResourceOptions.MacroExpand := False;
  Result.ResourceOptions.EscapeExpand := False;
  Result.ResourceOptions.ParamCreate := False;
  Result.ResourceOptions.ParamExpand := False;
  Result.Open;
end;

function FixtureStatements(const pFile: string): TArray<string>;
var
  vLine, vCurrent: string;
begin
  Result := nil;
  vCurrent := '';
  for vLine in TFile.ReadAllLines(pFile) do
  begin
    if vLine.StartsWith('--') then
      Continue;
    if vLine.Trim = '^' then
    begin
      if vCurrent.Trim <> '' then
        Result := Result + [vCurrent.Trim];
      vCurrent := '';
    end
    else
      vCurrent := vCurrent + vLine + sLineBreak;
  end;
end;

function Statements(const pPlan: TRgPlan; const pName: string): TArray<string>;
var
  vFile: TRgPlanFile;
begin
  Result := nil;
  if FindPlanFile(pPlan, pName, vFile) then
    Result := vFile.Statements;
end;

procedure RunAll(pConn: TFDConnection; const pStatements: TArray<string>; var pFailures: string);
var
  vSql: string;
begin
  for vSql in pStatements do
    try
      pConn.ExecSQL(vSql);
    except
      on E: Exception do
        pFailures := pFailures + vSql.Substring(0, 80) + ': ' + E.Message + ' | ';
    end;
end;

{ the stand-in for regen-build's load step: rows in key order through parameters, one commit per table }
procedure CopyRows(pSource, pTarget: TFDConnection; const pLoad: TRgLoad; var pFailures: string);
var
  vSel, vIns: TFDQuery;
  vCols, vParams: TArray<string>;
  i: Integer;
begin
  vCols := nil;
  vParams := nil;
  for i := 0 to High(pLoad.Columns) do
  begin
    vCols := vCols + [QuoteName(pLoad.Columns[i].Name)];
    vParams := vParams + [':P' + IntToStr(i)];
  end;
  vSel := TFDQuery.Create(nil);
  vIns := TFDQuery.Create(nil);
  try
    vSel.Connection := pSource;
    vSel.SQL.Text := 'SELECT ' + string.Join(', ', vCols) + ' FROM ' + QuoteName(pLoad.Table);
    vIns.Connection := pTarget;
    vIns.ResourceOptions.ParamCreate := True;
    vIns.ResourceOptions.ParamExpand := True;
    vIns.SQL.Text := 'INSERT INTO ' + QuoteName(pLoad.Table) + ' (' + string.Join(', ', vCols) + ') VALUES (' +
      string.Join(', ', vParams) + ')';
    try
      vSel.Open;
      while not vSel.Eof do
      begin
        for i := 0 to vSel.FieldCount - 1 do
          vIns.Params[i].AssignFieldValue(vSel.Fields[i], vSel.Fields[i].Value);
        vIns.ExecSQL;
        vSel.Next;
      end;
    except
      on E: Exception do
        pFailures := pFailures + 'load ' + pLoad.Table + ': ' + E.Message + ' | ';
    end;
  finally
    vIns.Free;
    vSel.Free;
  end;
end;

procedure SetGenerators(pSource, pTarget: TFDConnection; const pModel: TFbSchemaModel; var pFailures: string);
var
  vGenerator: TFbGenerator;
  vValue: Int64;
begin
  for vGenerator in pModel.GeneratorFacts do
  begin
    vValue := pSource.ExecSQLScalar('SELECT GEN_ID(' + QuoteName(vGenerator.Name) + ', 0) FROM RDB$DATABASE');
    RunAll(pTarget, ['SET GENERATOR ' + QuoteName(vGenerator.Name) + ' TO ' + IntToStr(vValue)], pFailures);
  end;
end;

function BuildTarget(const pPlan: TRgPlan; const pSourceFile, pTargetFile: string): string;
var
  vSource, vTarget: TFDConnection;
  vLoad: TRgLoad;
  vName: string;
begin
  Result := '';
  vSource := OpenConn(pSourceFile, False);
  vTarget := OpenConn(pTargetFile, True);
  try
    for vName in ['10-domains.sql', '20-tables.sql', '25-generators.sql'] do
      RunAll(vTarget, Statements(pPlan, vName), Result);
    for vLoad in pPlan.Loads do
      if vLoad.From = RG_FROM_SOURCE then
        CopyRows(vSource, vTarget, vLoad, Result);
    for vName in ['40-keys.sql', '45-computed.sql', '50-checks.sql', '55-fks.sql', '57-indices.sql'] do
      RunAll(vTarget, Statements(pPlan, vName), Result);
    SetGenerators(vSource, vTarget, pPlan.Target, Result);
    for vName in ['70-procedural.sql', '80-grants.sql', '90-comments.sql'] do
      RunAll(vTarget, Statements(pPlan, vName), Result);
  finally
    vTarget.Free;
    vSource.Free;
  end;
end;

function PlanFromLive(const pSourceFile: string): TRgPlan;
var
  vConn: TFDConnection;
  vSources: TFbSchemaSources;
  vInput: TRgPlanInput;
  vTable: TFbTable;
begin
  vInput := Default(TRgPlanInput);
  vConn := OpenConn(pSourceFile, False);
  try
    vSources := OpenFbSchemaSources(vConn);
    try
      vInput.Source := ReadSchemaModel(vSources, 'live', pSourceFile);
    finally
      FreeFbSchemaSources(vSources);
    end;
    vInput.Procedural := ReadProceduralObjects(vConn, []);
    for vTable in vInput.Source.Tables do
      if vTable.RelationKind = 'persistent' then
        vInput.RowCounts := vInput.RowCounts + [RgTableCount(vTable.Name,
          vConn.ExecSQLScalar('SELECT COUNT(*) FROM ' + QuoteName(vTable.Name)))];
  finally
    vConn.Free;
  end;
  vInput.Repo := vInput.Source;
  vInput.RepoName := 'live.dlrepo';
  vInput.HasSource := True;
  vInput.SourceName := pSourceFile;
  vInput.HasProcedural := True;
  Result := BuildRegenPlan(vInput);
end;

function Mutated(const pTargetFile, pName, pSql: string): string;
var
  vConn: TFDConnection;
begin
  Result := TPath.Combine(GDir, pName + '.fdb');
  TFile.Copy(pTargetFile, Result);
  vConn := OpenConn(Result, False);
  try
    vConn.ExecSQL(pSql);
  finally
    vConn.Free;
  end;
end;

{ ---- C: the CLI adapter (repo regen-plan / regen-verify), end to end on the live files ------------------------------ }

procedure TestCli(const pSourceFile, pTargetFile: string);
var
  vRepoPath, vPlanDir, vManifest: string;
  vConn: TFDConnection;
  vSources: TFbSchemaSources;
  vModel: TFbSchemaModel;
  vSet: TFrChangeSet;
  vWarn: TArray<string>;
  vArgs: TRegenArgs;
  vEntry: TFrBackupEntry;
  vHash: string;
begin
  vArgs := ParseRegenArgs(['--plan-dir', 'P', '--source', 'S', '--target', 'T', '--for-swap', '--select', 'all', '--json']);
  Check('C1 flags parse', (vArgs.PlanDir = 'P') and (vArgs.Source = 'S') and (vArgs.Target = 'T') and vArgs.ForSwap
    and (vArgs.Select = 'all') and vArgs.Json and (vArgs.Output = ''));
  vRepoPath := TPath.Combine(GDir, 'live.dlrepo');
  CreateRepository(vRepoPath, REPO_SCHEMA_VERSION_REGEN);
  vPlanDir := TPath.Combine(GDir, 'cliplan');
  Check('C2 regen-plan on a repository without captured facts is refused (2)',
    RunRepoRegenPlan(vRepoPath, ParseRegenArgs(['--output', vPlanDir])) = 2);
  vConn := OpenConn(pSourceFile, False);
  try
    vSources := OpenFbSchemaSources(vConn);
    try
      vModel := ReadSchemaModel(vSources, 'live', pSourceFile);
    finally
      FreeFbSchemaSources(vSources);
    end;
  finally
    vConn.Free;
  end;
  vConn := OpenRepository(vRepoPath, False);
  try
    vSet := PlanSchemaChanges(vConn, vModel, ssmSeed, vWarn);
    ApplySchemaChanges(vConn, vModel, ssmSeed, vSet.Changes, Now);
  finally
    vConn.Free;
  end;
  Check('C3 regen-plan without --output is refused (2)', RunRepoRegenPlan(vRepoPath, ParseRegenArgs(['--source', ScratchConn(pSourceFile)])) = 2);
  Check('C4 an unknown --select id is refused (2)', RunRepoRegenPlan(vRepoPath, ParseRegenArgs(['--source', ScratchConn(pSourceFile),
    '--output', TPath.Combine(GDir, 'bad'), '--select', 'drop-table:NOPE'])) = 2);
  { INT-FIX-A: SchemaSeed keeps the quoted table "Mixed Case" and its column rows under the real name (it used to
    upper-case the columns, and this plan then had to BLOCK dropping them): the plan has no change and no BLOCKED. }
  Check('C5 regen-plan from the repository seeded by refresh-schema + the live source: written, no change, nothing BLOCKED (0)',
    (RunRepoRegenPlan(vRepoPath, ParseRegenArgs(['--source', ScratchConn(pSourceFile), '--output', vPlanDir])) = 0)
    and CheckPlanDir(vPlanDir, vHash)
    and TFile.ReadAllText(TPath.Combine(vPlanDir, RG_FILE_REPORT)).Contains('changes: 0, BLOCKED: 0'));  Check('C6 regen-verify of the built target against the CLI plan: 0 (the repository round trip lost no fact)',
    RunRepoRegenVerify(ParseRegenArgs(['--plan-dir', vPlanDir, '--source', ScratchConn(pSourceFile), '--target', ScratchConn(pTargetFile)])) = 0);
  Check('C7 regen-verify with a changed row: 1', RunRepoRegenVerify(ParseRegenArgs(['--plan-dir', vPlanDir, '--source', ScratchConn(pSourceFile),
    '--target', ScratchConn(TPath.Combine(GDir, 'row.fdb'))])) = 1);
  Check('C8 regen-verify without --target is refused (2)', RunRepoRegenVerify(ParseRegenArgs(['--plan-dir', vPlanDir, '--source',
    ScratchConn(pSourceFile)])) = 2);
  Check('C9 --for-swap without a backup that covers this source is refused (2)', RunRepoRegenVerify(ParseRegenArgs(['--plan-dir', vPlanDir, '--source',
    ScratchConn(pSourceFile), '--target', ScratchConn(pTargetFile), '--for-swap'])) = 2);
  vManifest := TPath.Combine(GDir, 'backups.txt');
  vEntry := Default(TFrBackupEntry);
  vEntry.FileName := TPath.Combine(GDir, 'src.fbk');
  vEntry.Database := pSourceFile;
  vEntry.Verified := fbvFull;
  vEntry.CreatedUtc := IncMinute(TTimeZone.Local.ToUniversalTime(Now), 1);
  vEntry.ModifiedUtc := vEntry.CreatedUtc;
  AddToBackupManifest(vManifest, vEntry);
  Check('C10 --for-swap with a verified backup newer than the source: 0 and the swap card',
    RunRepoRegenVerify(ParseRegenArgs(['--plan-dir', vPlanDir, '--source', ScratchConn(pSourceFile), '--target', ScratchConn(pTargetFile),
    '--for-swap', '--backup-manifest', vManifest])) = 0);
end;
procedure TestLive;
var
  vEmbed, vSourceFile, vTargetFile, vPlanDir, vSql, vFailures, vStamp: string;
  vConn: TFDConnection;
  vPlan: TRgPlan;
  vResult: TRgVerifyResult;
  vItems: TArray<TRgVerifyItem>;
begin
  vEmbed := GetEnvironmentVariable('DL_TEST_FB_EMBED');
  if (vEmbed = '') or not TFile.Exists(TPath.Combine(vEmbed, 'fbclient.dll')) then
  begin
    Writeln('SKIP F no private embedded Firebird (DL_TEST_FB_EMBED)');
    Exit;
  end;
  GFbLink := TFDPhysFBDriverLink.Create(nil);
  GFbLink.VendorLib := TPath.Combine(vEmbed, 'fbclient.dll');
  vSourceFile := TPath.Combine(GDir, 'source.fdb');
  vConn := OpenConn(vSourceFile, True);
  try
    for vSql in FixtureStatements(TPath.Combine(ExtractFilePath(ParamStr(0)), 'source.sql')) do
      vConn.ExecSQL(vSql);
  finally
    vConn.Free;
  end;
  Check('F1 fixture source database created', TFile.Exists(vSourceFile));
  vPlan := PlanFromLive(vSourceFile);
  Check('F2 a plan of the source against itself: no change, nothing blocked, nothing left out',
    (Length(vPlan.Changes) = 0) and (vPlan.BlockedCount = 0) and (Length(vPlan.Skipped) = 0), string.Join(' | ', vPlan.Skipped));
  vPlanDir := TPath.Combine(GDir, 'plan');
  WriteRegenPlan(vPlan, vPlanDir);
  vStamp := TFile.ReadAllText(TPath.Combine(vPlanDir, RG_FILE_FACTS));
  vTargetFile := TPath.Combine(GDir, 'target.fdb');
  vFailures := BuildTarget(vPlan, vSourceFile, vTargetFile);
  Check('F3 every plan statement runs on a new database (10 .. 90)', vFailures = '', vFailures);
  vResult := RunRegenVerify(vPlanDir, ScratchConn(vSourceFile), ScratchConn(vTargetFile));
  Check('F4 regen-verify: 0 findings (non-vacuous: 7 tables compared)', (Length(vResult.Items) = 0)
    and (vResult.TablesCompared = 7), ItemsText(vResult.Items) + ' tables=' + IntToStr(vResult.TablesCompared));

  vItems := RunRegenVerify(vPlanDir, ScratchConn(vSourceFile),
    ScratchConn(Mutated(vTargetFile, 'row', 'UPDATE CUSTOMER SET NAME = ''Alicia'' WHERE ID = 1'))).Items;
  Check('F5 positive control: a changed row is a content finding', HasKind(vItems, rvkContent, 'CUSTOMER'), ItemsText(vItems));
  vItems := RunRegenVerify(vPlanDir, ScratchConn(vSourceFile), ScratchConn(Mutated(vTargetFile, 'idx', 'DROP INDEX IX_ORD_STAMP'))).Items;
  Check('F6 positive control: a missing index is a schema finding', HasKind(vItems, rvkSchema, 'INDEX IX_ORD_STAMP'), ItemsText(vItems));
  vItems := RunRegenVerify(vPlanDir, ScratchConn(vSourceFile), ScratchConn(Mutated(vTargetFile, 'trg', 'DROP TRIGGER ORD_BI'))).Items;
  Check('F7 positive control: a missing trigger is a procedural finding', HasKind(vItems, rvkProcedural, 'ORD_BI'), ItemsText(vItems));
  vItems := RunRegenVerify(vPlanDir, ScratchConn(vSourceFile),
    ScratchConn(Mutated(vTargetFile, 'gen', 'SET GENERATOR G_ORD TO ' + IntToStr(SEQ_LOWER)))).Items;
  Check('F8 positive control: a lower generator is a generator finding', HasKind(vItems, rvkGenerator, 'G_ORD'), ItemsText(vItems));
  vItems := RunRegenVerify(vPlanDir, ScratchConn(vSourceFile),
    ScratchConn(Mutated(vTargetFile, 'dup', 'INSERT INTO "Mixed Case" VALUES (2, NULL)'))).Items;
  Check('F9 positive control: an extra duplicate row in a table without a key is a rows finding', HasKind(vItems, rvkRows, 'Mixed Case'),
    ItemsText(vItems));

  TestCli(vSourceFile, vTargetFile);
  Check('F10 source as target is refused', Raises(procedure begin RunRegenVerify(vPlanDir, ScratchConn(vSourceFile),
    ScratchConn(vSourceFile)) end, 'same database'));
  TFile.AppendAllText(TPath.Combine(vPlanDir, '20-tables.sql'), '-- edited' + #13#10);
  Check('F11 an edited plan directory is refused', Raises(procedure begin RunRegenVerify(vPlanDir, ScratchConn(vSourceFile),
    ScratchConn(vTargetFile)) end, 'plan hash'));
  Check('F12 CreateDatabase in a connection is refused', Raises(procedure begin RunRegenVerify(vPlanDir,
    ScratchConn(vSourceFile) + ';CreateDatabase=Yes', ScratchConn(vTargetFile)) end, ''));
  Check('F13 the source is unchanged (its live facts equal the plan written before every verify)',
    SchemaFactsText(PlanFromLive(vSourceFile).Target) = vStamp);
  vConn := OpenConn(vSourceFile, False);
  try
    Check('F14 source generator untouched', vConn.ExecSQLScalar('SELECT GEN_ID(G_ORD, 0) FROM RDB$DATABASE') = SEQ_SOURCE);
  finally
    vConn.Free;
  end;
end;

begin
  GDir := TPath.Combine(TPath.GetTempPath, 'drag-lint-regenverify-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(GDir);
  try
    try
      TestPure;
      TestLive;
    except
      on E: Exception do
        Check('X unexpected exception', False, E.ClassName + ': ' + E.Message);
    end;
  finally
    FreeAndNil(GFbLink);
    try
      TDirectory.Delete(GDir, True);
    except
      Writeln('note: scratch folder kept: ', GDir);
    end;
  end;
  Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail]));
  if GFail > 0 then
    ExitCode := 1;
end.
