unit DLT.V171lookupcache.Migrate;

/// <summary>1.71 lane LOOKUPCACHE: repository schema 11 -> 12 widens DL_FIELDS_INFO.DESTTABLE from 35 to 68 characters and adds
/// DL_DATASET_ORIGINS.</summary>
/// <remarks>Spec: docs\wiki\repo-lookup-caches.md. The old file is made with the schema 11 table set. Category
/// v171lookupcache.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>`repo migrate` of an old repository file.</summary>
  [TestFixture]
  [Category('v171lookupcache')]
  TDLV171LookupCacheMigrateTest = class
  strict private
    FDir: string;
    FRepo: string;
    procedure Sql(const pSql: array of string);
    function Scalar(const pSql: string): string;
  public
    /// <summary>A schema 11 repository with a real lookup row, an odd row and a home.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>M1: the positive control: schema 11 refuses a 47 character DESTTABLE.</summary>
    [Test] procedure M1_OldSchemaRefusesLongName;
    /// <summary>M2: the dry run names the widened column and the new table and writes nothing.</summary>
    [Test] procedure M2_DryRun;
    /// <summary>M3: --apply writes the backup, keeps every row and value, and then the long name fits; 69 characters do not.</summary>
    [Test] procedure M3_Apply;
    /// <summary>M4: a migrated file and a new one have the same declared columns in DL_FIELDS_INFO.</summary>
    [Test] procedure M4_SameAsNew;
    /// <summary>M5: the text backup of a schema 12 file with an origin row restores it.</summary>
    [Test] procedure M5_BackupKeepsOrigins;
    /// <summary>M6: a schema 1 file migrates in one step too.</summary>
    [Test] procedure M6_FromSchema1;
    /// <summary>M7: an index and a trigger somebody put on DL_FIELDS_INFO are there after the copy.</summary>
    [Test] procedure M7_KeepsIndexAndTrigger;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DLT.Engine,
  DLT.WorkDir;

const
  OLD_SCHEMA = 11;
  LONG_HOME = '@frmCache171.memCustomersPreloadedForFastLookup';
  SQL_LONG = 'UPDATE "DL_FIELDS_INFO" SET "DESTTABLE" = ''' + LONG_HOME + ''' WHERE "FIELD_NAME" = ''CUSTNAME''';
  SQL_COLUMNS = 'SELECT GROUP_CONCAT(C, '','') FROM (SELECT "name" || '' '' || "type" || '' '' || "notnull" || '' '' || ' +
    'COALESCE("dflt_value", '''') AS C FROM pragma_table_info(''DL_FIELDS_INFO'') ORDER BY "name")';

procedure TDLV171LookupCacheMigrateTest.Sql(const pSql: array of string);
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

function TDLV171LookupCacheMigrateTest.Scalar(const pSql: string): string;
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

procedure TDLV171LookupCacheMigrateTest.Setup;
begin
  FDir := TDLWorkDir.New('v171lookupcache');
  FRepo := TPath.Combine(FDir, 'old.dlrepo');
  CreateRepository(FRepo, OLD_SCHEMA);
  Sql(['INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND", "ISLOOKUP", "DESTTABLE", "DESTVALUE", "NOTES") ' +
    'VALUES (''ORDERS'', ''CUSTNAME'', 3, 1, ''CUSTOMERS'', ''NAME'', ''kept  '')',
    'INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND") VALUES (''CUSTOMERS'', ''NAME'', 1)',
    'INSERT INTO "DL_DATASET_HOMES" ("HOME_NAME", "FORM_NAME", "DATASET_NAME") VALUES (''' + LONG_HOME +
    ''', ''frmCache171'', ''memCustomersPreloadedForFastLookup'')']);
end;

procedure TDLV171LookupCacheMigrateTest.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV171LookupCacheMigrateTest.M1_OldSchemaRefusesLongName;
var
  VRefused: Boolean;
begin
  VRefused := False;
  try
    Sql([SQL_LONG]);
  except
    on Exception do
      VRefused := True;
  end;
  Assert.IsTrue(VRefused, 'schema 11 holds 35 characters');
end;

procedure TDLV171LookupCacheMigrateTest.M2_DryRun;
var
  VR: TDLRunResult;
  VBefore: TBytes;
begin
  VBefore := TFile.ReadAllBytes(FRepo);
  VR := TDLEngine.Run(['repo', 'migrate', '--repo', FRepo], FDir);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'v11 -> v12: ');
  Assert.Contains(VR.Both, 'widen DL_FIELDS_INFO.DESTTABLE 35 to 68');
  Assert.Contains(VR.Both, 'create DL_DATASET_ORIGINS');
  Assert.AreEqual(TEncoding.ANSI.GetString(VBefore), TEncoding.ANSI.GetString(TFile.ReadAllBytes(FRepo)), 'a dry run writes nothing');
end;

procedure TDLV171LookupCacheMigrateTest.M3_Apply;
var
  VR: TDLRunResult;
  VRefused: Boolean;
begin
  VR := TDLEngine.Run(['repo', 'migrate', '--repo', FRepo, '--apply'], FDir);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.AreEqual<Integer>(1, Length(TDirectory.GetFiles(FDir, '*.before-migrate-*.txt')), 'the backup');
  Assert.AreEqual('12', Scalar('PRAGMA user_version'));
  Assert.AreEqual('12', Scalar('SELECT "META_VALUE" FROM "DL_META" WHERE "META_KEY" = ''schema_version'''));
  Assert.AreEqual('2', Scalar('SELECT COUNT(*) FROM "DL_FIELDS_INFO"'));
  Assert.AreEqual('CUSTOMERS|NAME|kept  |3', Scalar('SELECT "DESTTABLE" || ''|'' || "DESTVALUE" || ''|'' || "NOTES" || ''|'' || ' +
    '"FIELD_KIND" FROM "DL_FIELDS_INFO" WHERE "FIELD_NAME" = ''CUSTNAME'''));
  Assert.AreEqual('1', Scalar('SELECT COUNT(*) FROM "DL_DATASET_HOMES"'));
  Assert.AreEqual('0', Scalar('SELECT COUNT(*) FROM sqlite_master WHERE "type" = ''table'' AND "name" LIKE ''%OLD%'''), 'no left-over table');
  Sql([SQL_LONG]);
  Assert.AreEqual(LONG_HOME, Scalar('SELECT "DESTTABLE" FROM "DL_FIELDS_INFO" WHERE "FIELD_NAME" = ''CUSTNAME'''));
  VRefused := False;
  try
    Sql(['UPDATE "DL_FIELDS_INFO" SET "DESTTABLE" = ''@' + StringOfChar('X', 68) + ''' WHERE "FIELD_NAME" = ''CUSTNAME''']);
  except
    on Exception do
      VRefused := True;
  end;
  Assert.IsTrue(VRefused, '69 characters are refused');
end;

procedure TDLV171LookupCacheMigrateTest.M4_SameAsNew;
var
  VMigrated: string;
begin
  TDLEngine.Run(['repo', 'migrate', '--repo', FRepo, '--apply'], FDir);
  VMigrated := Scalar(SQL_COLUMNS);
  FRepo := TPath.Combine(FDir, 'new.dlrepo');
  CreateRepository(FRepo);
  Assert.AreEqual(Scalar(SQL_COLUMNS), VMigrated);
end;

procedure TDLV171LookupCacheMigrateTest.M5_BackupKeepsOrigins;
var
  VR: TDLRunResult;
  VText, VNew: string;
begin
  TDLEngine.Run(['repo', 'migrate', '--repo', FRepo, '--apply'], FDir);
  Sql([SQL_LONG, 'INSERT INTO "DL_DATASET_ORIGINS" ("HOME_NAME", "POSITION", "PATTERN", "SOURCE_TABLES") VALUES (''' + LONG_HOME +
    ''', 1, ''copy-dataset'', ''CUSTOMERS'')']);
  VText := TPath.Combine(FDir, 'b.txt');
  VNew := TPath.Combine(FDir, 'restored.dlrepo');
  VR := TDLEngine.Run(['repo', 'backup', '--repo', FRepo, '--output', VText], FDir);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  CreateRepository(VNew);
  VR := TDLEngine.Run(['repo', 'restore', '--repo', VNew, '--in', VText, '--replace'], FDir);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  FRepo := VNew;
  Assert.AreEqual('copy-dataset|CUSTOMERS', Scalar('SELECT "PATTERN" || ''|'' || "SOURCE_TABLES" FROM "DL_DATASET_ORIGINS"'));
  Assert.AreEqual(LONG_HOME, Scalar('SELECT "DESTTABLE" FROM "DL_FIELDS_INFO" WHERE "FIELD_NAME" = ''CUSTNAME'''));
end;

procedure TDLV171LookupCacheMigrateTest.M6_FromSchema1;
var
  VR: TDLRunResult;
begin
  FRepo := TPath.Combine(FDir, 'one.dlrepo');
  CreateRepository(FRepo, 1);
  Sql(['INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "ISCALCULATED") VALUES (''ORDERS'', ''NET'', 1)']);
  VR := TDLEngine.Run(['repo', 'migrate', '--repo', FRepo, '--apply'], FDir);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.AreEqual('2', Scalar('SELECT "FIELD_KIND" FROM "DL_FIELDS_INFO"'));
  Assert.AreEqual('12', Scalar('PRAGMA user_version'));
end;

procedure TDLV171LookupCacheMigrateTest.M7_KeepsIndexAndTrigger;
var
  VR: TDLRunResult;
begin
  Sql(['CREATE INDEX my_index ON "DL_FIELDS_INFO" ("DESTTABLE")',
    'CREATE TRIGGER my_trigger AFTER DELETE ON "DL_FIELDS_INFO" BEGIN DELETE FROM "DL_EXCEPTIONS"; END']);
  VR := TDLEngine.Run(['repo', 'migrate', '--repo', FRepo, '--apply'], FDir);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.AreEqual('2', Scalar('SELECT COUNT(*) FROM sqlite_master WHERE "tbl_name" = ''DL_FIELDS_INFO'' AND "name" LIKE ''my_%'''));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171LookupCacheMigrateTest);

end.