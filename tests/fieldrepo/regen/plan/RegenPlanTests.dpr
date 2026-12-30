program RegenPlanTests;

{$APPTYPE CONSOLE}

{ drag-lint 1.64 lane RG-A -- console tests of the regeneration planner (SPEC-db-regeneration sections 3, 4, 5.3,
  5.4 and 8 run_fieldrepo_regen_plan / _changes). Pure: the schema models come from DDL text (FbDdl), the
  repository round trip uses a scratch SQLite repository; no Firebird.
  P = plan files and plan hash, C = the change list and selection, L = the load map, R = the repository reader,
  W = the plan directory. Output: PASS / FAIL lines, then "SUMMARY pass=N fail=M"; exit 0 only when fail=0. }

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  FireDAC.Stan.Intf,
  FireDAC.Stan.Option,
  FireDAC.Stan.Error,
  FireDAC.UI.Intf,
  FireDAC.Phys.Intf,
  FireDAC.Stan.Def,
  FireDAC.Stan.Pool,
  FireDAC.Stan.Async,
  FireDAC.Phys,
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
  DRagLint.Core.DirWalk in '..\..\..\..\src\core\DRagLint.Core.DirWalk.pas',
  DRagLint.Sql.WideBind in '..\..\..\..\src\sql\DRagLint.Sql.WideBind.pas',
  DRagLint.FieldRepo.Schema in '..\..\..\..\src\sql\DRagLint.FieldRepo.Schema.pas',
  DRagLint.FieldRepo.ChangeSet in '..\..\..\..\src\sql\DRagLint.FieldRepo.ChangeSet.pas',
  DRagLint.FieldRepo.FbSchemaRead in '..\..\..\..\src\sql\DRagLint.FieldRepo.FbSchemaRead.pas',
  DRagLint.FieldRepo.NoneRecord in '..\..\..\..\src\sql\DRagLint.FieldRepo.NoneRecord.pas',
  DRagLint.Core.PageHint in '..\..\..\..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\..\..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\..\..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FormText in '..\..\..\..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.FieldRepo.FbDdl in '..\..\..\..\src\sql\DRagLint.FieldRepo.FbDdl.pas',
  DRagLint.FieldRepo.DomainBind in '..\..\..\..\src\sql\DRagLint.FieldRepo.DomainBind.pas',
  DRagLint.FieldRepo.SchemaSeed in '..\..\..\..\src\sql\DRagLint.FieldRepo.SchemaSeed.pas',
  DRagLint.FieldRepo.RegenProc in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenProc.pas',
  DRagLint.FieldRepo.RegenSql in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenSql.pas',
  DRagLint.FieldRepo.RegenRepoRead in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenRepoRead.pas',
  DRagLint.FieldRepo.RegenPlan in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenPlan.pas',
  DRagLint.FieldRepo.DbProvider in '..\..\..\..\src\sql\DRagLint.FieldRepo.DbProvider.pas',
  DRagLint.FieldRepo.DbProviderFb in '..\..\..\..\src\sql\DRagLint.FieldRepo.DbProviderFb.pas',
  DRagLint.FieldRepo.FbImport in '..\..\..\..\src\sql\DRagLint.FieldRepo.FbImport.pas',
  DRagLint.FieldRepo.FbTypes in '..\..\..\..\src\sql\DRagLint.FieldRepo.FbTypes.pas',
  DRagLint.FieldRepo.Kinds in '..\..\..\..\src\sql\DRagLint.FieldRepo.Kinds.pas',
  DRagLint.FieldRepo.RegenDdl in '..\..\..\..\src\sql\DRagLint.FieldRepo.RegenDdl.pas',
  DRagLint.Sql.FbConnString in '..\..\..\..\src\sql\DRagLint.Sql.FbConnString.pas',
  DRagLint.Core.OutputEncoding in '..\..\..\..\src\core\DRagLint.Core.OutputEncoding.pas';

const
  SOURCE_DDL =
    'CREATE DOMAIN D_CODE AS VARCHAR(20) NOT NULL CHECK (VALUE <> '''');' + sLineBreak +
    'CREATE SEQUENCE G_ORD START WITH 1 INCREMENT BY 1;' + sLineBreak +
    'CREATE TABLE CUSTOMER (ID INTEGER NOT NULL, CODE D_CODE, NAME VARCHAR(40) CHARACTER SET UTF8, ' +
    'NOTE VARCHAR(10) CHARACTER SET UTF8, CONSTRAINT PK_CUSTOMER PRIMARY KEY (ID));' + sLineBreak +
    'CREATE TABLE ORD (ID BIGINT NOT NULL, CUST_ID INTEGER, QTY SMALLINT DEFAULT 0, PRICE NUMERIC(9,2), ' +
    'TOTAL COMPUTED BY (QTY * PRICE), STAMP TIMESTAMP, CONSTRAINT PK_ORD PRIMARY KEY (ID), ' +
    'CONSTRAINT FK_ORD_CUST FOREIGN KEY (CUST_ID) REFERENCES CUSTOMER (ID) ON DELETE CASCADE, ' +
    'CONSTRAINT CK_QTY CHECK (QTY >= 0));' + sLineBreak +
    'CREATE TABLE OLD_STUFF (A INTEGER NOT NULL, CONSTRAINT PK_OLD PRIMARY KEY (A));' + sLineBreak +
    'CREATE TABLE LINKS (ID INTEGER NOT NULL, OLD_A INTEGER, CONSTRAINT PK_LINKS PRIMARY KEY (ID), ' +
    'CONSTRAINT FK_LINK_OLD FOREIGN KEY (OLD_A) REFERENCES OLD_STUFF (A));' + sLineBreak +
    'CREATE GLOBAL TEMPORARY TABLE TMP_IDS (ID INTEGER) ON COMMIT DELETE ROWS;' + sLineBreak +
    'CREATE TABLE EXT_T EXTERNAL FILE ''ext.txt'' (A CHAR(2));' + sLineBreak +
    'CREATE DESCENDING INDEX IX_ORD_STAMP ON ORD (STAMP);' + sLineBreak +
    'CREATE INDEX IX_CUST_UP ON CUSTOMER COMPUTED BY (UPPER(NAME));' + sLineBreak +
    'COMMENT ON TABLE CUSTOMER IS ''Customers'';' + sLineBreak;
  { the repository: NAME widened, NOTE narrowed, EMAIL added, QTY widened, STAMP + its index dropped, OLD_STUFF gone,
    NEW_T and MUST_T added (MUST_T.V is NOT NULL without a default on a new column of an existing table: CUSTOMER.MUST) }
  REPO_DDL =
    'CREATE DOMAIN D_CODE AS VARCHAR(20) NOT NULL CHECK (VALUE <> '''');' + sLineBreak +
    'CREATE SEQUENCE G_ORD START WITH 1 INCREMENT BY 1;' + sLineBreak +
    'CREATE TABLE CUSTOMER (ID INTEGER NOT NULL, CODE D_CODE, NAME VARCHAR(80) CHARACTER SET UTF8, ' +
    'NOTE VARCHAR(5) CHARACTER SET UTF8, EMAIL VARCHAR(60) CHARACTER SET UTF8, MUST INTEGER NOT NULL, ' +
    'CONSTRAINT PK_CUSTOMER PRIMARY KEY (ID));' + sLineBreak +
    'CREATE TABLE ORD (ID BIGINT NOT NULL, CUST_ID INTEGER, QTY INTEGER DEFAULT 0, PRICE NUMERIC(9,2), ' +
    'TOTAL COMPUTED BY (QTY * PRICE), CONSTRAINT PK_ORD PRIMARY KEY (ID), ' +
    'CONSTRAINT FK_ORD_CUST FOREIGN KEY (CUST_ID) REFERENCES CUSTOMER (ID) ON DELETE CASCADE, ' +
    'CONSTRAINT CK_QTY CHECK (QTY >= 0));' + sLineBreak +
    'CREATE TABLE LINKS (ID INTEGER NOT NULL, OLD_A INTEGER, CONSTRAINT PK_LINKS PRIMARY KEY (ID), ' +
    'CONSTRAINT FK_LINK_OLD FOREIGN KEY (OLD_A) REFERENCES OLD_STUFF (A));' + sLineBreak +
    'CREATE GLOBAL TEMPORARY TABLE TMP_IDS (ID INTEGER) ON COMMIT DELETE ROWS;' + sLineBreak +
    'CREATE TABLE EXT_T EXTERNAL FILE ''ext.txt'' (A CHAR(2));' + sLineBreak +
    'CREATE TABLE NEW_T (ID INTEGER NOT NULL, CONSTRAINT PK_NEW PRIMARY KEY (ID));' + sLineBreak +
    'CREATE INDEX IX_CUST_UP ON CUSTOMER COMPUTED BY (UPPER(NAME));' + sLineBreak +
    'COMMENT ON TABLE CUSTOMER IS ''Customers'';' + sLineBreak;
  PLAN_FILES: array[0..14] of string = ('00-database.sql', '10-domains.sql', '20-tables.sql', '25-generators.sql',
    '30-load.json', '40-keys.sql', '45-computed.sql', '50-checks.sql', '55-fks.sql', '57-indices.sql',
    '60-generators.sql', '70-procedural.sql', '80-grants.sql', '90-comments.sql', 'report.txt');
  ORD_ROWS = 42;
  BLOCKED_DEFAULT = 4;

var
  GPass, GFail: Integer;
  GDir: string;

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

function ModelOf(const pDdl: string): TFbSchemaModel;
begin
  Result := ReadDdlText(pDdl, 'fixture.sql').Model;
end;

function Input(const pRepoDdl: string; const pSelect: string = ''): TRgPlanInput;
begin
  Result := Default(TRgPlanInput);
  Result.Repo := ModelOf(pRepoDdl);
  Result.RepoName := 'fixture.dlrepo';
  Result.HasSource := True;
  Result.Source := ModelOf(SOURCE_DDL);
  Result.SourceName := 'C:\fixture\source.fdb';
  Result.RowCounts := [RgTableCount('ORD', ORD_ROWS)];
  Result.Select := pSelect;
end;

function FileText(const pPlan: TRgPlan; const pName: string): string;
var
  vFile: TRgPlanFile;
begin
  Result := '';
  if FindPlanFile(pPlan, pName, vFile) then
    Result := vFile.Text;
end;

function ChangeIds(const pPlan: TRgPlan): string;
var
  vChange: TRgChange;
  vList: TStringList;
begin
  vList := TStringList.Create;
  try
    vList.Sorted := True;
    for vChange in pPlan.Changes do
      if vChange.Kind <> rgcObject then
        vList.Add(vChange.Id + (if vChange.Blocked then '!' else '') + (if vChange.Selected then '+' else ''));
    Result := vList.CommaText;
  finally
    vList.Free;
  end;
end;

function HasColumn(const pModel: TFbSchemaModel; const pTable, pColumn: string; out pCol: TFbColumn): Boolean;
var
  vCol: TFbColumn;
begin
  for vCol in pModel.Columns do
    if (vCol.TableName = pTable) and (vCol.ColumnName = pColumn) then
    begin
      pCol := vCol;
      Exit(True);
    end;
  pCol := Default(TFbColumn);
  Result := False;
end;

function HasTable(const pModel: TFbSchemaModel; const pTable: string): Boolean;
var
  vTable: TFbTable;
begin
  Result := False;
  for vTable in pModel.Tables do
    if vTable.Name = pTable then
      Exit(True);
end;

function FindLoad(const pPlan: TRgPlan; const pTable: string; out pLoad: TRgLoad): Boolean;
var
  vLoad: TRgLoad;
begin
  for vLoad in pPlan.Loads do
    if vLoad.Table = pTable then
    begin
      pLoad := vLoad;
      Exit(True);
    end;
  pLoad := Default(TRgLoad);
  Result := False;
end;

function LoadExpr(const pLoad: TRgLoad; const pColumn: string): string;
var
  vCol: TRgLoadColumn;
begin
  Result := '<absent>';
  for vCol in pLoad.Columns do
    if vCol.Name = pColumn then
      Exit(vCol.Expression);
end;

function AsciiCrlf(const pText: string): Boolean;
var
  i: Integer;
begin
  Result := pText <> '';
  for i := 1 to Length(pText) do
    if (Ord(pText[i]) > 127) or ((pText[i] = #10) and ((i = 1) or (pText[i - 1] <> #13)))
      or ((pText[i] = #13) and ((i = Length(pText)) or (pText[i + 1] <> #10))) then
      Exit(False);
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

{ ---- P: files and hash --------------------------------------------------------------------------------------------- }

procedure TestFiles;
var
  vInput: TRgPlanInput;
  vPlan, vAgain: TRgPlan;
  vName, vMissing, vBad: string;
  vFile: TRgPlanFile;
begin
  vInput := Input(SOURCE_DDL);
  vPlan := BuildRegenPlan(vInput);
  Check('P1 same repository and source: no change, nothing blocked', (ChangeIds(vPlan) = '') and (vPlan.BlockedCount = 0),
    ChangeIds(vPlan));
  vMissing := '';
  for vName in PLAN_FILES do
    if not FindPlanFile(vPlan, vName, vFile) then
      vMissing := vMissing + ' ' + vName;
  Check('P2 every plan file of spec section 3 is there, plus plan.json and schema.facts', (vMissing = '')
    and FindPlanFile(vPlan, 'plan.json', vFile) and FindPlanFile(vPlan, 'schema.facts', vFile), vMissing);
  vBad := '';
  for vFile in vPlan.Files do
    if not AsciiCrlf(vFile.Text) then
      vBad := vBad + ' ' + vFile.Name;
  Check('P3 every file is 7-bit ASCII with CRLF line ends', vBad = '', vBad);
  vAgain := BuildRegenPlan(vInput);
  Check('P4 deterministic: same inputs, same hash and same plan.json', (vPlan.Hash = vAgain.Hash) and (vPlan.Hash <> '')
    and (FileText(vPlan, 'plan.json') = FileText(vAgain, 'plan.json')), vPlan.Hash + ' / ' + vAgain.Hash);
  Check('P5 the hash is PlanHashOf the files and plan.json carries it', (vPlan.Hash = PlanHashOf(vPlan.Files))
    and FileText(vPlan, 'plan.json').Contains('"plan_hash": "' + vPlan.Hash + '"'));
  Check('P6 another repository gives another hash', BuildRegenPlan(Input(REPO_DDL)).Hash <> vPlan.Hash);
  Check('P7 20-tables: stored columns only -- no key, no CHECK, no COMPUTED BY',
    FileText(vPlan, '20-tables.sql').Contains('CREATE TABLE "ORD" ("ID" BIGINT NOT NULL, "CUST_ID" INTEGER, "QTY" SMALLINT DEFAULT 0')
    and not FileText(vPlan, '20-tables.sql').Contains('PRIMARY KEY') and not FileText(vPlan, '20-tables.sql').Contains('COMPUTED')
    and not FileText(vPlan, '20-tables.sql').Contains('CHECK'), FileText(vPlan, '20-tables.sql'));
  Check('P8 10-domains / 25-generators', FileText(vPlan, '10-domains.sql').Contains('CREATE DOMAIN "D_CODE" AS VARCHAR(20)')
    and FileText(vPlan, '25-generators.sql').Contains('CREATE SEQUENCE "G_ORD" START WITH 1 INCREMENT BY 1;'),
    FileText(vPlan, '10-domains.sql') + FileText(vPlan, '25-generators.sql'));
  Check('P9 40-keys before 55-fks: PK with its index name, FK with its rule',
    FileText(vPlan, '40-keys.sql').Contains('ADD CONSTRAINT "PK_ORD" PRIMARY KEY ("ID")')
    and FileText(vPlan, '55-fks.sql').Contains('FOREIGN KEY ("CUST_ID") REFERENCES "CUSTOMER" ("ID") ON DELETE CASCADE')
    and not FileText(vPlan, '40-keys.sql').Contains('FOREIGN'), FileText(vPlan, '40-keys.sql') + FileText(vPlan, '55-fks.sql'));
  Check('P10 45-computed adds TOTAL and moves it back to position 5',
    FileText(vPlan, '45-computed.sql').Contains('ALTER TABLE "ORD" ADD "TOTAL" ')
    and FileText(vPlan, '45-computed.sql').Contains('COMPUTED BY (QTY * PRICE)')
    and FileText(vPlan, '45-computed.sql').Contains('ALTER TABLE "ORD" ALTER COLUMN "TOTAL" POSITION 5'), FileText(vPlan, '45-computed.sql'));
  Check('P11 50-checks / 57-indices', FileText(vPlan, '50-checks.sql').Contains('ADD CONSTRAINT "CK_QTY" CHECK (QTY >= 0)')
    and FileText(vPlan, '57-indices.sql').Contains('CREATE DESCENDING INDEX "IX_ORD_STAMP" ON "ORD" ("STAMP")')
    and FileText(vPlan, '57-indices.sql').Contains('CREATE INDEX "IX_CUST_UP" ON "CUSTOMER" COMPUTED BY (UPPER(NAME))'),
    FileText(vPlan, '50-checks.sql') + FileText(vPlan, '57-indices.sql'));
  Check('P12 GTT is created as GLOBAL TEMPORARY and gets no load; EXTERNAL is refused and reported',
    FileText(vPlan, '20-tables.sql').Contains('CREATE GLOBAL TEMPORARY TABLE "TMP_IDS" ("ID" INTEGER) ON COMMIT DELETE ROWS')
    and not FileText(vPlan, '20-tables.sql').Contains('EXT_T') and FileText(vPlan, 'report.txt').Contains('EXT_T')
    and not FileText(vPlan, '30-load.json').Contains('"TMP_IDS"'), FileText(vPlan, 'report.txt'));
  Check('P13 60-generators holds the restart formula, 90-comments the table comment',
    FileText(vPlan, '60-generators.sql').Contains('"G_ORD"') and FileText(vPlan, '90-comments.sql').Contains('COMMENT ON TABLE "CUSTOMER" IS ''Customers'';'),
    FileText(vPlan, '60-generators.sql'));
  Check('P14 00-database: options as comments only, never a CREATE DATABASE statement',
    FileText(vPlan, '00-database.sql').Contains('-- ') and not FileText(vPlan, '00-database.sql').Contains(';'),
    FileText(vPlan, '00-database.sql'));
end;

procedure TestProcedural;
var
  vInput: TRgPlanInput;
  vObj: TRgObject;
  vPlan: TRgPlan;
begin
  vInput := Input(SOURCE_DDL);
  vObj := Default(TRgObject);
  vObj.Kind := rgkException;
  vObj.Name := 'E_X';
  vObj.Source := 'boom';
  vInput.HasProcedural := True;
  vInput.Procedural.Objects := [vObj];
  vInput.Procedural.Roles := ['R_X'];
  vPlan := BuildRegenPlan(vInput);
  Check('P15 70-procedural / 80-grants come from the procedural extract',
    FileText(vPlan, '70-procedural.sql').Contains('CREATE OR ALTER EXCEPTION "E_X"') and FileText(vPlan, '70-procedural.sql').Contains('SET TERM')
    and FileText(vPlan, '80-grants.sql').Contains('CREATE ROLE "R_X"'), FileText(vPlan, '70-procedural.sql'));
  Check('P16 without an extract 70 says so (no statement)', not FileText(BuildRegenPlan(Input(SOURCE_DDL)), '70-procedural.sql').Contains('CREATE'));
end;

{ ---- C: change list and selection ---------------------------------------------------------------------------------- }

procedure TestChanges;
var
  vPlan: TRgPlan;
  vCol: TFbColumn;
  vChange: TRgChange;
  vObjects: string;
begin
  vPlan := BuildRegenPlan(Input(REPO_DDL));
  Check('C1 change ids, BLOCKED (!) and selected (+) under the default selection',
    ChangeIds(vPlan) = 'add-column:CUSTOMER.EMAIL+,add-column:CUSTOMER.MUST!,add-table:NEW_T+,' +
    'change-column:CUSTOMER.NOTE!,drop-column:ORD.STAMP!,drop-table:OLD_STUFF!,' +
    'widen-column:CUSTOMER.NAME+,widen-column:ORD.QTY+', ChangeIds(vPlan));
  Check('C2 blocked count', vPlan.BlockedCount = BLOCKED_DEFAULT, IntToStr(vPlan.BlockedCount));
  Check('C3 default: widenings and additions applied', HasColumn(vPlan.Target, 'CUSTOMER', 'NAME', vCol) and (vCol.CharLength = 80)
    and HasColumn(vPlan.Target, 'CUSTOMER', 'EMAIL', vCol) and HasTable(vPlan.Target, 'NEW_T'), IntToStr(vCol.CharLength));
  Check('C4 default: blocked changes keep the source shape (NOTE 10, STAMP kept, OLD_STUFF kept, MUST absent)',
    HasColumn(vPlan.Target, 'CUSTOMER', 'NOTE', vCol) and (vCol.CharLength = 10) and HasColumn(vPlan.Target, 'ORD', 'STAMP', vCol)
    and HasTable(vPlan.Target, 'OLD_STUFF') and not HasColumn(vPlan.Target, 'CUSTOMER', 'MUST', vCol));
  vObjects := '';
  for vChange in vPlan.Changes do
    if vChange.Kind = rgcObject then
      vObjects := vObjects + vChange.Id + ' ';
  Check('C5 object differences are listed (the dropped index), never blocked', vObjects.Contains('object:INDEX IX_ORD_STAMP'), vObjects);
  Check('C6 the report names every BLOCKED change with its reason', FileText(vPlan, 'report.txt').Contains('BLOCKED drop-column:ORD.STAMP')
    and FileText(vPlan, 'report.txt').Contains('BLOCKED change-column:CUSTOMER.NOTE'), FileText(vPlan, 'report.txt'));

  vPlan := BuildRegenPlan(Input(REPO_DDL, 'drop-column:ORD.STAMP,change-column:CUSTOMER.NOTE'));
  Check('C7 an explicit list selects exactly those ids (blocked ones by their own id)',
    not HasColumn(vPlan.Target, 'ORD', 'STAMP', vCol) and HasColumn(vPlan.Target, 'CUSTOMER', 'NOTE', vCol) and (vCol.CharLength = 5)
    and HasColumn(vPlan.Target, 'CUSTOMER', 'NAME', vCol) and (vCol.CharLength = 40) and not HasTable(vPlan.Target, 'NEW_T'));
  Check('C8 the report lists the dropped column for its CSV (RG-PUMP writes it)', FileText(vPlan, 'report.txt').Contains('dropped\ORD.STAMP.csv'),
    FileText(vPlan, 'report.txt'));
  Check('C9 all never selects a BLOCKED change', HasColumn(BuildRegenPlan(Input(REPO_DDL, 'all')).Target, 'ORD', 'STAMP', vCol));
  Check('C10 an unknown id is refused', Raises(procedure begin BuildRegenPlan(Input(REPO_DDL, 'drop-column:ORD.NOPE')) end, 'drop-column:ORD.NOPE'));

  vPlan := BuildRegenPlan(Input(REPO_DDL, 'all,drop-table:OLD_STUFF'));
  Check('C11 dropping a referenced table skips the FK onto it and says so',
    not HasTable(vPlan.Target, 'OLD_STUFF') and not FileText(vPlan, '55-fks.sql').Contains('FK_LINK_OLD')
    and FileText(vPlan, 'report.txt').Contains('FK_LINK_OLD'), FileText(vPlan, 'report.txt'));
  vPlan := BuildRegenPlan(Input(REPO_DDL));
  Check('C12 a kept source table keeps its own constraints (FK onto it stays)', FileText(vPlan, '40-keys.sql').Contains('"PK_OLD"')
    and FileText(vPlan, '55-fks.sql').Contains('"FK_LINK_OLD"'), FileText(vPlan, '55-fks.sql'));
end;

{ ---- L: the load map ------------------------------------------------------------------------------------------------ }

procedure TestLoad;
var
  vInput: TRgPlanInput;
  vPlan: TRgPlan;
  vLoad: TRgLoad;
begin
  vInput := Input(REPO_DDL);
  vInput.SeedTables := ['NEW_T'];
  vPlan := BuildRegenPlan(vInput);
  Check('L1 ORD loads from the source in PK order with the counted rows', FindLoad(vPlan, 'ORD', vLoad) and (vLoad.From = 'source')
    and (string.Join(',', vLoad.OrderBy) = 'ID') and (vLoad.ExpectedRows = ORD_ROWS), vLoad.From);
  Check('L2 a widened column loads through a CAST; computed columns are not loaded',
    (LoadExpr(vLoad, 'QTY') = 'CAST("QTY" AS INTEGER)') and (LoadExpr(vLoad, 'TOTAL') = '<absent>') and (LoadExpr(vLoad, 'ID') = '"ID"'),
    LoadExpr(vLoad, 'QTY'));
  Check('L3 an added column takes its default (empty expression)', FindLoad(vPlan, 'CUSTOMER', vLoad) and (LoadExpr(vLoad, 'EMAIL') = '')
    and (vLoad.ExpectedRows = -1), LoadExpr(vLoad, 'EMAIL'));
  Check('L4 a new table with a seed file loads from the seed', FindLoad(vPlan, 'NEW_T', vLoad) and (vLoad.From = 'seed'), vLoad.From);
  vPlan := BuildRegenPlan(Input(REPO_DDL));
  Check('L5 a new table without a seed file starts empty', FindLoad(vPlan, 'NEW_T', vLoad) and (vLoad.From = 'empty'), vLoad.From);
  Check('L6 30-load.json carries table, from, columns, order_by, expected_rows',
    FileText(vPlan, '30-load.json').Contains('"table": "ORD"') and FileText(vPlan, '30-load.json').Contains('"expected_rows": 42')
    and FileText(vPlan, '30-load.json').Contains('"CAST(\"QTY\" AS INTEGER)"'), FileText(vPlan, '30-load.json'));
end;

{ ---- R: repository round trip --------------------------------------------------------------------------------------- }

procedure TestRepoRead;
var
  vPath: string;
  vConn: TFDConnection;
  vModel, vBack: TFbSchemaModel;
  vSet: TFrChangeSet;
  vWarn: TArray<string>;
begin
  vModel := ModelOf(SOURCE_DDL);
  vPath := TPath.Combine(GDir, 'round.dlrepo');
  CreateRepository(vPath, REPO_SCHEMA_VERSION_REGEN);
  vConn := OpenRepository(vPath, False);
  try
    Check('R1 a repository without captured facts is refused', Raises(procedure begin ReadRepoSchemaModel(vConn) end, 'refresh-schema'));
    vSet := PlanSchemaChanges(vConn, vModel, ssmSeed, vWarn);
    ApplySchemaChanges(vConn, vModel, ssmSeed, vSet.Changes, Now);
    vBack := ReadRepoSchemaModel(vConn);
  finally
    vConn.Free;
  end;
  Check('R2 seed then read back: the schema facts are the same', SchemaFactsText(vBack) = SchemaFactsText(vModel),
    SchemaFactsText(vBack) + '<<>>' + SchemaFactsText(vModel));
  Check('R3 facts text is non-trivial (positive control)', SchemaFactsText(vModel).Contains('COLUMN ORD.TOTAL')
    and SchemaFactsText(vModel).Contains('INDEX IX_ORD_STAMP'));
  (* TAILS166-F N4: two identical unnamed constraints are two facts, not one *)
  var vDup := Default(TFbSchemaModel);
  SetLength(vDup.Constraints, 2);
  for var vK := 0 to 1 do
  begin
    vDup.Constraints[vK].Name := 'INTEG_' + IntToStr(vK + 1);
    vDup.Constraints[vK].TableName := 'T';
    vDup.Constraints[vK].Kind := 'UNIQUE';
    vDup.Constraints[vK].Columns := ['A'];
  end;
  var vDupText := SchemaFactsText(vDup);
  Check('R3a two identical unnamed constraints give two facts (a missing duplicate stays visible)',
    Length(vDupText.Split(['CONSTRAINT T:UNIQUE:A'])) = 3, vDupText);
  vPath := TPath.Combine(GDir, 'old.dlrepo');
  CreateRepository(vPath, REPO_SCHEMA_VERSION_SLICE2);
  vConn := OpenRepository(vPath, True);
  try
    Check('R4 a schema-7 repository is refused', Raises(procedure begin ReadRepoSchemaModel(vConn) end, 'schema'));
  finally
    vConn.Free;
  end;
end;

{ ---- W: plan directory ---------------------------------------------------------------------------------------------- }

procedure TestWrite;
var
  vPlan: TRgPlan;
  vDir, vHash: string;
begin
  vPlan := BuildRegenPlan(Input(REPO_DDL));
  vDir := TPath.Combine(GDir, 'plan');
  WriteRegenPlan(vPlan, vDir);
  Check('W1 written plan directory checks out', CheckPlanDir(vDir, vHash) and (vHash = vPlan.Hash), vHash);
  Check('W2 bytes on disk are the plan text', TFile.ReadAllText(TPath.Combine(vDir, '20-tables.sql')) = FileText(vPlan, '20-tables.sql'));
  TFile.AppendAllText(TPath.Combine(vDir, '40-keys.sql'), '-- edited' + #13#10);
  Check('W3 an edited file is a stale plan (positive control)', not CheckPlanDir(vDir, vHash));
  TFile.WriteAllText(TPath.Combine(vDir, 'journal.txt'), 'CREATED');
  Check('W4 a plan directory a build has started from is not overwritten', Raises(procedure begin WriteRegenPlan(vPlan, vDir) end, 'journal'));
end;

begin
  GDir := TPath.Combine(TPath.GetTempPath, 'drag-lint-regenplan-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(GDir);
  try
    try
      TestFiles;
      TestProcedural;
      TestChanges;
      TestLoad;
      TestRepoRead;
      TestWrite;
    except
      on E: Exception do
        Check('X unexpected exception', False, E.ClassName + ': ' + E.Message);
    end;
  finally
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
