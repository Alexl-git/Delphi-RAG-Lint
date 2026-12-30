unit DLT.V314repocheck.BreakingRows;

/// <summary>2.14: `repo alter-table` lists the rows that break a NOT NULL or a CHECK before the table is tightened.</summary>
/// <remarks>Spec: docs\wiki\repo-alter-table.md. Category v314repocheck.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process,
  DLT.V314repocheck.Fb;

type
  /// <summary>The condition of a CHECK text; no database.</summary>
  [TestFixture]
  [Category('v314repocheck')]
  TDLV314ConditionTest = class
  public
    /// <summary>The outer brackets go; VALUE of a domain becomes the column, but not inside a string, a quoted name, a comment or a
    /// longer word.</summary>
    [Test] procedure K1_Condition;
  end;

  /// <summary>The dry run on databases made for the test.</summary>
  [TestFixture]
  [Category('v314repocheck')]
  TDLV314BreakingRowsTest = class
  strict private
    FFb: TScratchFb;
    procedure Prepare(const pWanted, pLive: string);
    function Dry(const pArgs: TArray<string>): TDLProcResult;
  public
    /// <summary>The private Firebird.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops it.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A new work folder.</summary>
    [Setup] procedure Setup;
    /// <summary>NOT NULL: number, key and value of the first rows, the SELECT; that SELECT runs in isql and gives all rows.</summary>
    [Test] procedure B1_NotNull;
    /// <summary>A table CHECK the database lacks: broken rows with the columns it names; a row where it is unknown is not listed.</summary>
    [Test] procedure B2_TableCheck;
    /// <summary>A CHECK the database has under another name and other spacing is no missing rule.</summary>
    [Test] procedure B3_CheckIsThere;
    /// <summary>The CHECK of a domain the column gets.</summary>
    [Test] procedure B4_DomainCheck;
    /// <summary>A table without a key: RDB$DB_KEY; a compound key: all its columns.</summary>
    [Test] procedure B5_Keys;
    /// <summary>--max-rows: 1 lists one and says how many more, 0 only counts, a word is refused.</summary>
    [Test] procedure B6_MaxRows;
    /// <summary>A CHECK on a column that is not in the database: "not tested", never "no row".</summary>
    [Test] procedure B7_NotTested;
    /// <summary>JSON: breaking_rows with null for NULL.</summary>
    [Test] procedure B8_Json;
    /// <summary>No row breaks the rule: said so, and the change stays checked.</summary>
    [Test] procedure B9_NoRow;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DRagLint.FieldRepo.BreakingRows;

const
  R_FILE = 'r.dlrepo';
  WANTED = 'wanted.fdb';
  LIVE = 'live.fdb';
  { five rows: QTY is NULL in 2 and 4, negative in 5 }
  ROWS = #10'COMMIT;'#10'INSERT INTO T VALUES (1, 10, ''a'');'#10'INSERT INTO T VALUES (2, NULL, ''b'');'#10'INSERT INTO T VALUES (3, 5, NULL);'#10
    + 'INSERT INTO T VALUES (4, NULL, NULL);'#10'INSERT INTO T VALUES (5, -7, ''e'');';
  LOOSE = 'CREATE TABLE T (ID INTEGER NOT NULL, QTY INTEGER, NAME VARCHAR(20), CONSTRAINT PK_T PRIMARY KEY (ID));';
  STRICT_QTY = 'CREATE TABLE T (ID INTEGER NOT NULL, QTY INTEGER NOT NULL, NAME VARCHAR(20), CONSTRAINT PK_T PRIMARY KEY (ID));';
  WITH_CHECK = 'CREATE TABLE T (ID INTEGER NOT NULL, QTY INTEGER, NAME VARCHAR(20), CONSTRAINT PK_T PRIMARY KEY (ID), CONSTRAINT CK_QTY CHECK (QTY > 0));';

procedure TDLV314ConditionTest.K1_Condition;
begin
  Assert.AreEqual('A > 0', CheckCondition('CHECK (A > 0)', ''));
  Assert.AreEqual('A > 0', CheckCondition(' check(A > 0) ', ''));
  Assert.AreEqual('"C" IN (1, 2)', CheckCondition('CHECK (value IN (1, 2))', '"C"'));
  Assert.AreEqual('"C" <> ''VALUE'' /* VALUE */ and VALUES1 > "VALUE"', CheckCondition('CHECK (VALUE <> ''VALUE'' /* VALUE */ and VALUES1 > "VALUE")', '"C"'));
  Assert.AreEqual('', CheckCondition('A > 0', ''));
  Assert.AreEqual('', CheckCondition('CHECK A > 0', ''));
end;

procedure TDLV314BreakingRowsTest.SetupFixture;
begin
  if TScratchFb.Available then
    FFb := TScratchFb.Create('v314breaking');
end;

procedure TDLV314BreakingRowsTest.TearDownFixture;
begin
  FreeAndNil(FFb);
end;

procedure TDLV314BreakingRowsTest.Setup;
begin
  if FFb = nil then
    Assert.Pass('SKIP no Firebird 4 on this machine');
  FFb.NewWork;
end;

{ The repository says what pWanted has; the live database is pLive. }
procedure TDLV314BreakingRowsTest.Prepare(const pWanted, pLive: string);
var
  VRun: TDLProcResult;
begin
  FFb.Make(WANTED, pWanted);
  FFb.Make(LIVE, pLive);
  VRun := FFb.Repo(['init', '--repo', R_FILE]);
  Assert.AreEqual<Integer>(0, VRun.ExitCode, VRun.Both);
  VRun := FFb.Repo(['seed-fb', '--repo', R_FILE, '--connection', FFb.Connection(WANTED), '--apply']);
  Assert.AreEqual<Integer>(0, VRun.ExitCode, VRun.Both);
end;

function TDLV314BreakingRowsTest.Dry(const pArgs: TArray<string>): TDLProcResult;
begin
  Result := FFb.Repo(['alter-table', '--repo', R_FILE, '--table', 'T', '--direction', 'repo-to-db', '--connection', FFb.Connection(LIVE)] + pArgs);
  Assert.AreEqual<Integer>(0, Result.ExitCode, Result.Both);
end;

procedure TDLV314BreakingRowsTest.B1_NotNull;
const
  ALL_ROWS = 'SELECT "ID", "QTY" FROM "T" WHERE "QTY" IS NULL ORDER BY "ID"';
var
  VText: string;
begin
  Prepare(STRICT_QTY, LOOSE + ROWS);
  VText := Dry([]).Both;
  Assert.Contains(VText, 'NOT NULL on QTY [1]: 2 row(s) break it');
  Assert.Contains(VText, 'ID = 2: QTY = NULL');
  Assert.Contains(VText, 'ID = 4: QTY = NULL');
  Assert.DoesNotContain(VText, 'ID = 1');
  Assert.Contains(VText, 'all of them: ' + ALL_ROWS + ';');
  { it runs as printed; isql raises on an error }
  FFb.Sql(LIVE, ALL_ROWS + ';');
end;

procedure TDLV314BreakingRowsTest.B2_TableCheck;
var
  VText: string;
begin
  Prepare(WITH_CHECK, LOOSE + ROWS);
  VText := Dry([]).Both;
  Assert.Contains(VText, 'CHECK CK_QTY (repo alter-table does not add it): 1 row(s) break it');
  Assert.Contains(VText, 'ID = 5: QTY = -7');
  Assert.DoesNotContain(VText, 'ID = 2');
  Assert.Contains(VText, 'WHERE NOT (QTY > 0) ORDER BY "ID";');
end;

procedure TDLV314BreakingRowsTest.B3_CheckIsThere;
begin
  Prepare(WITH_CHECK, 'CREATE TABLE T (ID INTEGER NOT NULL, QTY INTEGER, NAME VARCHAR(20), CONSTRAINT PK_T PRIMARY KEY (ID), CONSTRAINT OTHER check ( qty>0 ));');
  Assert.DoesNotContain(Dry([]).Both, 'rows that break');
end;

procedure TDLV314BreakingRowsTest.B4_DomainCheck;
var
  VText: string;
begin
  Prepare('CREATE DOMAIN D_POS AS INTEGER CHECK (VALUE > 0 OR VALUE = -1);'#10
    + 'CREATE TABLE T (ID INTEGER NOT NULL, QTY D_POS, NAME VARCHAR(20), CONSTRAINT PK_T PRIMARY KEY (ID));', LOOSE + ROWS);
  VText := Dry([]).Both;
  Assert.Contains(VText, 'CHECK of domain D_POS on QTY');
  Assert.Contains(VText, '1 row(s) break it');
  Assert.Contains(VText, 'ID = 5: QTY = -7');
  Assert.Contains(VText, 'WHERE NOT ("QTY" > 0 OR "QTY" = -1) ORDER BY "ID";');
end;

procedure TDLV314BreakingRowsTest.B5_Keys;
var
  VText: string;
begin
  Prepare('CREATE TABLE T (ID INTEGER, QTY INTEGER NOT NULL, NAME VARCHAR(20));', 'CREATE TABLE T (ID INTEGER, QTY INTEGER, NAME VARCHAR(20));' + ROWS);
  VText := Dry([]).Both;
  Assert.Contains(VText, 'RDB$DB_KEY = 8');
  Assert.DoesNotContain(VText, 'cannot be listed');
  Assert.Contains(VText, 'SELECT HEX_ENCODE(CAST(RDB$DB_KEY AS CHAR(8) CHARACTER SET OCTETS)), "QTY" FROM "T" WHERE "QTY" IS NULL;');
  FFb.NewWork;
  Prepare('CREATE TABLE T (ID INTEGER NOT NULL, QTY INTEGER NOT NULL, NAME VARCHAR(20) NOT NULL, PRIMARY KEY (NAME, ID));',
    'CREATE TABLE T (ID INTEGER NOT NULL, QTY INTEGER, NAME VARCHAR(20) NOT NULL, PRIMARY KEY (NAME, ID));'#10'COMMIT;'#10'INSERT INTO T VALUES (2, NULL, ''b'');');
  VText := Dry([]).Both;
  Assert.Contains(VText, 'NAME = b, ID = 2: QTY = NULL');
end;

procedure TDLV314BreakingRowsTest.B6_MaxRows;
var
  VText: string;
  VRun: TDLProcResult;
begin
  Prepare(STRICT_QTY, LOOSE + ROWS);
  VText := Dry(['--max-rows', '1']).Both;
  Assert.Contains(VText, 'ID = 2: QTY = NULL');
  Assert.DoesNotContain(VText, 'ID = 4');
  Assert.Contains(VText, '1 more');
  VText := Dry(['--max-rows', '0']).Both;
  Assert.Contains(VText, '2 row(s) break it');
  Assert.DoesNotContain(VText, 'ID = 2');
  VRun := FFb.Repo(['alter-table', '--repo', R_FILE, '--table', 'T', '--direction', 'repo-to-db', '--connection', FFb.Connection(LIVE), '--max-rows', 'all']);
  Assert.AreEqual<Integer>(1, VRun.ExitCode, VRun.Both);
  Assert.Contains(VRun.Both, '--max-rows takes a number');
end;

procedure TDLV314BreakingRowsTest.B7_NotTested;
var
  VText: string;
begin
  Prepare('CREATE TABLE T (ID INTEGER NOT NULL, QTY INTEGER, NAME VARCHAR(20), PRICE INTEGER, CONSTRAINT PK_T PRIMARY KEY (ID), CONSTRAINT CK_P CHECK (PRICE > QTY));',
    LOOSE + ROWS);
  VText := Dry([]).Both;
  Assert.Contains(VText, 'CHECK CK_P (repo alter-table does not add it): not tested: ');
  Assert.DoesNotContain(VText, 'no row breaks it');
end;

procedure TDLV314BreakingRowsTest.B8_Json;
var
  VRoot: TJSONValue;
begin
  Prepare(STRICT_QTY, LOOSE + ROWS);
  VRoot := TJSONObject.ParseJSONValue(Dry(['--json']).StdOut);
  try
    Assert.IsNotNull(VRoot);
    Assert.AreEqual<Integer>(2, VRoot.GetValue<Integer>('breaking_rows[0].count'));
    Assert.AreEqual('not-null', VRoot.GetValue<string>('breaking_rows[0].kind'));
    Assert.AreEqual('2', VRoot.GetValue<string>('breaking_rows[0].rows[0].key.ID'));
    Assert.IsTrue(VRoot.FindValue('breaking_rows[0].rows[0].values.QTY') is TJSONNull);
  finally
    VRoot.Free;
  end;
end;

procedure TDLV314BreakingRowsTest.B9_NoRow;
var
  VText: string;
begin
  Prepare(STRICT_QTY, LOOSE + #10'COMMIT;'#10'INSERT INTO T VALUES (1, 10, ''a'');');
  VText := Dry([]).Both;
  Assert.Contains(VText, 'NOT NULL on QTY [1]: no row breaks it');
  Assert.DoesNotContain(VText, 'BLOCKED: ');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV314ConditionTest);
  TDUnitX.RegisterTestFixture(TDLV314BreakingRowsTest);

end.
