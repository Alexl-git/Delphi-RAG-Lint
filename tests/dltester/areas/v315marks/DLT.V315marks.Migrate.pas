unit DLT.V315marks.Migrate;

/// <summary>2.15 lane SCHEMA315: repository schema 15 (DL_FIELDS_INFO.LONG_LABEL and SENSITIVE), the way there and back.</summary>
/// <remarks>Spec: docs\wiki\field-repository-schema.md. The sample tables are invented. Category v315marks.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>`repo migrate`, `repo migrate --undo` and the files that must stay as they are.</summary>
  [TestFixture]
  [Category('v315marks')]
  TDLV315MarksMigrateTest = class
  strict private
    FDir: string;
    FRepo: string;
    procedure Sql(const pSql: array of string);
    function Scalar(const pSql: string): string;
    function Engine(const pArgs: TArray<string>): TDLRunResult;
    class procedure Ok(const pResult: TDLRunResult); static;
    function AllRows: string;
    function FileText: string;
    procedure SetVersion(pVersion: Integer);
  public
    /// <summary>A schema 14 repository with odd texts, an index and a trigger.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>M1: the dry run names both columns and changes no byte.</summary>
    [Test] procedure M1_DryRun;
    /// <summary>M2: --apply keeps every value of every table, writes the backup and prints the row count.</summary>
    [Test] procedure M2_Apply;
    /// <summary>M3: no other command upgrades the file: it is still schema 14 after commands that read and write it.</summary>
    [Test] procedure M3_NeverWithoutYes;
    /// <summary>M4: a schema 14 backup is restored as schema 14, also into a missing file.</summary>
    [Test] procedure M4_RestoreKeepsVersion;
    /// <summary>M5: a migrated file and a new one have the same declared columns.</summary>
    [Test] procedure M5_SameAsNew;
    /// <summary>M6: a schema 1 file and a schema 2 file with Field events migrate too: the row check allows the move.</summary>
    [Test]
    [TestCase('1', '1')]
    [TestCase('2', '2')]
    procedure M6_FromOldest(pVersion: Integer);
    /// <summary>U1: undo without --apply counts what gets lost and changes no byte.</summary>
    [Test] procedure U1_DryRun;
    /// <summary>U2: undo keeps every value of schema 14, also one written after the migration; its backup holds the new texts.</summary>
    [Test] procedure U2_Apply;
    /// <summary>U3: undo of a schema 14 file is no error and changes no byte.</summary>
    [Test] procedure U3_NothingToUndo;
    /// <summary>U4: a trigger that names a new column stops the undo and nothing is changed.</summary>
    [Test] procedure U4_Blocked;
    /// <summary>N1: a schema newer than the engine is refused by reading and writing commands with the way out; no byte changes.</summary>
    [Test]
    [TestCase('info', 'info')]
    [TestCase('migrate', 'migrate|--apply')]
    [TestCase('undo', 'migrate|--undo|--apply')]
    [TestCase('check', 'check')]
    [TestCase('backup', 'backup')]
    [TestCase('event-side', 'event-side|--derive|--apply')]
    [TestCase('describe', 'describe|--table|DEMO_ORDER')]
    procedure N1_NewerRefused(const pArgs: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DLT.WorkDir;

const
  OLD_SCHEMA = 14;
  NEW_SCHEMA = 15;
  SQL_COLUMNS = 'SELECT GROUP_CONCAT(C, '','') FROM (SELECT "name" || '' '' || "type" || '' '' || "notnull" || '' '' || ' +
    'COALESCE("dflt_value", '''') AS C FROM pragma_table_info(''DL_FIELDS_INFO'') ORDER BY "name")';
  SQL_MARK = 'UPDATE "DL_FIELDS_INFO" SET "LONG_LABEL" = ''Quantity ordered by the customer'', "SENSITIVE" = ''personal'' ' +
    'WHERE "FIELD_NAME" = ''QTY''';

procedure TDLV315MarksMigrateTest.Sql(const pSql: array of string);
var
  VConn: TFDConnection;
  VSql: string;
begin
  VConn := OpenRepository(FRepo, False);
  try
    for VSql in pSql do
      VConn.ExecSQL(VSql);
  finally
    VConn.Free;
  end;
end;

function TDLV315MarksMigrateTest.Scalar(const pSql: string): string;
var
  VConn: TFDConnection;
begin
  VConn := OpenRepository(FRepo, True);
  try
    Result := string(VConn.ExecSQLScalar(pSql));
  finally
    VConn.Free;
  end;
end;

function TDLV315MarksMigrateTest.Engine(const pArgs: TArray<string>): TDLRunResult;
begin
  Result := TDLEngine.Run(TArray<string>.Create('repo') + pArgs + TArray<string>.Create('--repo', FRepo), FDir);
end;

class procedure TDLV315MarksMigrateTest.Ok(const pResult: TDLRunResult);
begin
  Assert.AreEqual<Integer>(0, pResult.ExitCode, pResult.Both);
end;

{ Every value of every schema 14 table with its storage class, in key order; the version row of DL_META left out. }
function TDLV315MarksMigrateTest.AllRows: string;
var
  VConn: TFDConnection;
  VQuery: TFDQuery;
  VTable: TRepoTable;
  VCol: TRepoColumn;
  VNames: TArray<string>;
  VText: TStringBuilder;
begin
  VConn := OpenRepository(FRepo, True);
  VText := TStringBuilder.Create;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := VConn;
    for VTable in RepoTablesFor(OLD_SCHEMA) do
    begin
      VNames := nil;
      for VCol in VTable.Columns do
        VNames := VNames + ['TYPEOF("' + VCol.Name + '") || HEX(COALESCE("' + VCol.Name + '", ''''))'];
      VQuery.Open('SELECT ' + string.Join(' || ''|'' || ', VNames) + ' AS R FROM "' + VTable.Name + '"' +
        (if VTable.Name = REPO_META_TABLE then ' WHERE "META_KEY" <> ''schema_version''' else '') + ' ORDER BY 1');
      while not VQuery.Eof do
      begin
        VText.Append(VTable.Name).Append(':').AppendLine(VQuery.Fields[0].AsString);
        VQuery.Next;
      end;
      VQuery.Close;
    end;
    Result := VText.ToString;
  finally
    VQuery.Free;
    VText.Free;
    VConn.Free;
  end;
end;

function TDLV315MarksMigrateTest.FileText: string;
begin
  Result := TEncoding.ANSI.GetString(TFile.ReadAllBytes(FRepo));
end;

procedure TDLV315MarksMigrateTest.SetVersion(pVersion: Integer);
begin
  Sql(['PRAGMA user_version = ' + IntToStr(pVersion)]);
end;

procedure TDLV315MarksMigrateTest.Setup;
begin
  FDir := TDLWorkDir.New('v315marks');
  FRepo := TPath.Combine(FDir, 'demo.dlrepo');
  CreateRepository(FRepo, OLD_SCHEMA);
  Sql(['INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "DISPLAY_LABEL", "FIELD_KIND", "NOTES", "ONVALIDATE_BODY") VALUES ' +
    '(''DEMO_ORDER'', ''QTY'', ''Qty  '', 1, ''line'' || CHAR(13, 10, 9) || ''two  '', ''if {{QTY}} < 0 then Abort;'')',
    'INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "DISPLAY_LABEL", "FIELD_KIND") VALUES (''DEMO_ORDER'', ''NAME'', CHAR(228, 8364), 1)',
    'INSERT INTO "DL_DATASETS_INFO" ("DS_ID", "SELECT_SQL") VALUES (7, ''SELECT 1'')',
    'INSERT INTO "DL_DATASET_EVENTS" ("OWNER_NAME", "EVENT_NAME", "EVENT_CODE") VALUES (''DEMO_ORDER'', ''BeforePost'', ''Beep;'')',
    'CREATE INDEX "IX_KIND" ON "DL_FIELDS_INFO" ("FIELD_KIND")',
    'CREATE TRIGGER "TR_NOTES" AFTER UPDATE OF "NOTES" ON "DL_FIELDS_INFO" BEGIN SELECT 1; END']);
end;

procedure TDLV315MarksMigrateTest.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV315MarksMigrateTest.M1_DryRun;
var
  VBefore: string;
  VR: TDLRunResult;
begin
  VBefore := FileText;
  VR := Engine(['migrate']);
  Ok(VR);
  Assert.Contains(VR.StdOut, 'v14 -> v15: add DL_FIELDS_INFO.LONG_LABEL, SENSITIVE, ');
  Assert.Contains(VR.StdOut, 'dry run: nothing written');
  Assert.AreEqual(VBefore, FileText);
end;

procedure TDLV315MarksMigrateTest.M2_Apply;
var
  VBefore: string;
  VR: TDLRunResult;
begin
  VBefore := AllRows;
  Assert.IsTrue(VBefore.Contains('DL_DATASET_EVENTS:'), 'control: the rows are read');
  VR := Engine(['migrate', '--apply']);
  Ok(VR);
  { 2 fields, 1 dataset, 1 dataset event }
  Assert.Contains(VR.StdOut, 'rows kept: 4 in ');
  Assert.AreEqual(VBefore, AllRows);
  Assert.AreEqual('15', Scalar('PRAGMA user_version'));
  Assert.AreEqual('15', Scalar('SELECT "META_VALUE" FROM "DL_META" WHERE "META_KEY" = ''schema_version'''));
  Assert.AreEqual('0', Scalar('SELECT COUNT(*) FROM "DL_FIELDS_INFO" WHERE "LONG_LABEL" IS NOT NULL OR "SENSITIVE" IS NOT NULL'));
  Assert.AreEqual('2', Scalar('SELECT COUNT(*) FROM sqlite_master WHERE "name" IN (''IX_KIND'', ''TR_NOTES'')'));
  Assert.AreEqual<Integer>(1, Length(TDirectory.GetFiles(FDir, '*.before-migrate-*.txt')), 'the backup');
  VR := Engine(['migrate', '--apply']);
  Ok(VR);
  Assert.Contains(VR.StdOut, 'already at schema 15');
end;

procedure TDLV315MarksMigrateTest.M3_NeverWithoutYes;
begin
  Ok(Engine(['info']));
  Ok(Engine(['describe', '--table', 'DEMO_ORDER']));
  Ok(Engine(['event-side', '--set', 'DEMO_ORDER.QTY.OnValidate=server']));
  Ok(Engine(['event-side', '--derive', '--apply']));
  Ok(Engine(['backup']));
  Ok(Engine(['restore', '--in', FRepo + '.txt', '--replace']));
  Assert.AreEqual('14', Scalar('PRAGMA user_version'));
  Assert.AreEqual('server', Scalar('SELECT "SIDE" FROM "DL_EVENT_SIDES" WHERE "EVENT_NAME" = ''OnValidate'''), 'control: the commands did write');
end;

procedure TDLV315MarksMigrateTest.M4_RestoreKeepsVersion;
var
  VBefore, VBackup: string;
begin
  VBefore := AllRows;
  VBackup := FRepo + '.txt';
  Ok(Engine(['backup']));
  FRepo := TPath.Combine(FDir, 'again.dlrepo');
  Ok(Engine(['restore', '--in', VBackup]));
  Assert.AreEqual('14', Scalar('PRAGMA user_version'));
  Assert.AreEqual(VBefore, AllRows);
end;

procedure TDLV315MarksMigrateTest.M5_SameAsNew;
var
  VMigrated: string;
begin
  Ok(Engine(['migrate', '--apply']));
  VMigrated := Scalar(SQL_COLUMNS);
  FRepo := TPath.Combine(FDir, 'new.dlrepo');
  CreateRepository(FRepo);
  Assert.AreEqual(Scalar(SQL_COLUMNS), VMigrated);
  Assert.AreEqual(IntToStr(NEW_SCHEMA), Scalar('PRAGMA user_version'));
end;

procedure TDLV315MarksMigrateTest.M6_FromOldest(pVersion: Integer);
begin
  FRepo := TPath.Combine(FDir, 'oldest.dlrepo');
  CreateRepository(FRepo, pVersion);
  Sql(['INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME") VALUES (''DEMO_ORDER'', ''QTY'')']);
  if pVersion > 1 then
    Sql(['INSERT INTO "DL_LAYOUT_EVENTS" ("TABLE_NAME", "FIELD_NAME", "LAYOUT_TYPE", "EVENT_NAME", "EVENT_CODE") VALUES ' +
      '(''DEMO_ORDER'', ''QTY'', ''Field'', ''OnValidate'', ''Abort;'')']);
  Ok(Engine(['migrate', '--apply']));
  Assert.AreEqual('15', Scalar('PRAGMA user_version'));
  Assert.AreEqual('1', Scalar('SELECT COUNT(*) FROM "DL_FIELDS_INFO"'));
  if pVersion > 1 then
    Assert.AreEqual('Abort;', Scalar('SELECT "ONVALIDATE_BODY" FROM "DL_FIELDS_INFO"'));
end;

procedure TDLV315MarksMigrateTest.U1_DryRun;
var
  VBefore: string;
  VR: TDLRunResult;
begin
  Ok(Engine(['migrate', '--apply']));
  Sql([SQL_MARK]);
  VBefore := FileText;
  VR := Engine(['migrate', '--undo']);
  Ok(VR);
  Assert.Contains(VR.StdOut, 'v15 -> v14: drop DL_FIELDS_INFO.LONG_LABEL (1 filled), SENSITIVE (1 filled), user_version 14');
  Assert.Contains(VR.StdOut, 'schema 14 has no place for 1 long labels and 1 sensitive marks');
  Assert.AreEqual(VBefore, FileText);
end;

procedure TDLV315MarksMigrateTest.U2_Apply;
var
  VBefore, VBackup: string;
begin
  Ok(Engine(['migrate', '--apply']));
  Sql([SQL_MARK, 'UPDATE "DL_FIELDS_INFO" SET "DISPLAY_LABEL" = ''later'' WHERE "FIELD_NAME" = ''NAME''']);
  VBefore := AllRows;
  Ok(Engine(['migrate', '--undo', '--apply']));
  Assert.AreEqual('14', Scalar('PRAGMA user_version'));
  Assert.AreEqual('14', Scalar('SELECT "META_VALUE" FROM "DL_META" WHERE "META_KEY" = ''schema_version'''));
  Assert.AreEqual(VBefore, AllRows);
  Assert.AreEqual('2', Scalar('SELECT COUNT(*) FROM sqlite_master WHERE "name" IN (''IX_KIND'', ''TR_NOTES'')'));
  VBackup := TDirectory.GetFiles(FDir, '*.before-undo-*.txt')[0];
  FRepo := TPath.Combine(FDir, 'again.dlrepo');
  Ok(Engine(['restore', '--in', VBackup]));
  Assert.AreEqual('Quantity ordered by the customer|personal', Scalar('SELECT "LONG_LABEL" || ''|'' || "SENSITIVE" FROM "DL_FIELDS_INFO" ' +
    'WHERE "FIELD_NAME" = ''QTY'''));
end;

procedure TDLV315MarksMigrateTest.U3_NothingToUndo;
var
  VBefore: string;
  VR: TDLRunResult;
begin
  VBefore := FileText;
  VR := Engine(['migrate', '--undo', '--apply']);
  Ok(VR);
  Assert.Contains(VR.StdOut, 'nothing to undo: the repository is schema 14');
  Assert.AreEqual(VBefore, FileText);
end;

procedure TDLV315MarksMigrateTest.U4_Blocked;
var
  VBefore: string;
begin
  Ok(Engine(['migrate', '--apply']));
  Sql([SQL_MARK, 'CREATE INDEX "IX_LONG" ON "DL_FIELDS_INFO" ("SENSITIVE")']);
  VBefore := AllRows;
  Assert.AreNotEqual<Integer>(0, Engine(['migrate', '--undo', '--apply']).ExitCode);
  Assert.AreEqual('15', Scalar('PRAGMA user_version'));
  Assert.AreEqual(VBefore, AllRows);
  Assert.AreEqual('1', Scalar('SELECT COUNT(*) FROM "DL_FIELDS_INFO" WHERE "LONG_LABEL" IS NOT NULL'));
end;

procedure TDLV315MarksMigrateTest.N1_NewerRefused(const pArgs: string);
var
  VBefore: string;
  VR: TDLRunResult;
begin
  SetVersion(REPO_SCHEMA_VERSION + 1);
  VBefore := FileText;
  VR := Engine(pArgs.Split(['|']));
  Assert.AreNotEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'a newer drag-lint wrote this repository');
  Assert.AreEqual(VBefore, FileText);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV315MarksMigrateTest);

end.
