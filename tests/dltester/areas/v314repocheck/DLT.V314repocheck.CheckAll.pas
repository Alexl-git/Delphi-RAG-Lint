unit DLT.V314repocheck.CheckAll;

/// <summary>2.14: `repo check-all`, the one check of a build server: 0 clean, 1 differences, 2 could not check.</summary>
/// <remarks>Spec: docs\wiki\repo-check-all.md. Forms from tests\fixtures\fieldrepo\flow3131. Category v314repocheck.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.FieldRepo.CheckAll,
  DLT.Process,
  DLT.V314repocheck.Fb;

type
  /// <summary>The rule that makes one verdict of the parts; no database.</summary>
  [TestFixture]
  [Category('v314repocheck')]
  TDLV314VerdictTest = class
  public
    /// <summary>A part that compared nothing is not checked, also without a problem line; one that compared is clean.</summary>
    [Test] procedure R1_NothingComparedIsNotClean;
    /// <summary>Differences and a part that could not be checked: not-checked wins, exit 2.</summary>
    [Test] procedure R2_NotCheckedWins;
    /// <summary>Every part skipped: not-checked, never clean.</summary>
    [Test] procedure R3_AllSkipped;
    /// <summary>Text instead of a plan, an empty plan and a refused unit are problems; an unchanged unit is counted.</summary>
    [Test] procedure R4_OrmPlan;
    /// <summary>A table without any unit is a note, half a pair (u without i) is a difference.</summary>
    [Test] procedure R5_MissingUnits;
  end;

  /// <summary>The verb on a repository, a database, a form and generated units made for the test.</summary>
  [TestFixture]
  [Category('v314repocheck')]
  TDLV314CheckAllTest = class
  strict private
    FFb: TScratchFb;
    function Check(const pArgs: TArray<string>): TDLProcResult;
    function Everything: TArray<string>;
    procedure Expect(pCode: Integer; const pRun: TDLProcResult; const pTexts: TArray<string>);
  public
    /// <summary>The private Firebird.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops it.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A database, a repository seeded from it, one form read into it, one ORM pair and one registry unit.</summary>
    [Setup] procedure Setup;
    /// <summary>All four parts agree: exit 0, and no file of the folder was changed.</summary>
    [Test] procedure C1_Clean;
    /// <summary>The database has another column and another type: exit 1, both named; after refresh-schema the units are stale.</summary>
    [Test] procedure C2_DatabaseThenUnits;
    /// <summary>A form states another caption: exit 1 with both values.</summary>
    [Test] procedure C3_Form;
    /// <summary>No input for a part, a missing form, a missing database, no repository: exit 2 each.</summary>
    [Test] procedure C4_CouldNotCheck;
    /// <summary>--skip leaves a part out and says so; an unknown part and an option that writes are refused with 2.</summary>
    [Test] procedure C5_Skip;
    /// <summary>--json is one object for every outcome, without the password.</summary>
    [Test] procedure C6_Json;
    /// <summary>A hand-edited region: the generator refuses to compare it, exit 2.</summary>
    [Test] procedure C7_EditedRegion;
    /// <summary>A server unit beside the class units without --server-dir: named, exit 2; with it: compared, exit 0.</summary>
    [Test] procedure C8_ServerUnit;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.Hash,
  System.JSON,
  DLT.Paths,
  DLT.WorkDir;

const
  TABLES = 'CREATE TABLE ORDERS (ORDER_ID INTEGER NOT NULL, CUSTOMER_ID INTEGER NOT NULL, ORDER_DATE DATE, QTY INTEGER, PRICE NUMERIC(15,2), '
    + 'TAX_RATE NUMERIC(5,2), CONSTRAINT PK_ORDERS PRIMARY KEY (ORDER_ID));'#10'CREATE TABLE PLAIN (ID INTEGER NOT NULL PRIMARY KEY);';
  DB = 'a.fdb';
  R_FILE = 'r.dlrepo';
  U_FILE = 'code\uORDERS.PAS';

function Part(pCompared: Integer): TFrAgreementPart;
begin
  Result := NewAgreementPart(PART_UNITS, 'units');
  Result.Compared := pCompared;
end;

function Report(const pParts: TArray<TFrAgreementPart>): TFrAgreementReport;
begin
  Result := Default(TFrAgreementReport);
  Result.Parts := pParts;
end;

procedure TDLV314VerdictTest.R1_NothingComparedIsNotClean;
begin
  Assert.AreEqual<Integer>(EXIT_NOT_CHECKED, Report([Part(3), Part(0)]).ExitCode);
  Assert.AreEqual<Integer>(EXIT_NOT_CHECKED, Report(nil).ExitCode, 'no part');
  Assert.AreEqual<Integer>(EXIT_AGREE, Report([Part(3), Part(1)]).ExitCode, 'control');
end;

procedure TDLV314VerdictTest.R2_NotCheckedWins;
var
  VDiffer, VBroken: TFrAgreementPart;
begin
  VDiffer := Part(3);
  VDiffer.Differ('changed', 'T.A', 'x');
  VBroken := Part(3);
  VBroken.Problem('cannot read');
  Assert.AreEqual<Integer>(EXIT_DIFFER, Report([VDiffer, Part(1)]).ExitCode, 'control');
  Assert.AreEqual<Integer>(EXIT_NOT_CHECKED, Report([VBroken, VDiffer]).ExitCode);
  Assert.AreEqual<Integer>(EXIT_NOT_CHECKED, Report([VDiffer, VBroken]).ExitCode);
end;

procedure TDLV314VerdictTest.R3_AllSkipped;
var
  VSkipped: TFrAgreementPart;
begin
  VSkipped := Part(0);
  VSkipped.Skipped := True;
  Assert.AreEqual<Integer>(EXIT_NOT_CHECKED, Report([VSkipped, VSkipped]).ExitCode);
  Assert.AreEqual<Integer>(EXIT_AGREE, Report([VSkipped, Part(1)]).ExitCode, 'control');
end;

function OrmPart(const pPlan: string): TFrAgreementPart;
begin
  Result := Part(0);
  AddOrmPlan(pPlan, Result);
end;

procedure TDLV314VerdictTest.R4_OrmPlan;
const
  UNCHANGED = '{"units":[{"file":"c\\uA.PAS","kind":"unchanged"}],"skipped":[%s]}';
begin
  Assert.IsTrue(OrmPart('repo update-orm: give --code-dir').Agreement = agrNotChecked, 'text');
  Assert.IsTrue(OrmPart('').Agreement = agrNotChecked, 'empty');
  Assert.IsTrue(OrmPart('{"units":[],"skipped":[]}').Agreement = agrNotChecked, 'no unit');
  Assert.IsTrue(OrmPart(Format(UNCHANGED, [''])).Agreement = agrClean, 'control');
  Assert.IsTrue(OrmPart(Format(UNCHANGED, ['{"text":"c\\uB.PAS: REFUSED, edited","refused":true}'])).Agreement = agrNotChecked, 'refused');
  Assert.IsTrue(OrmPart(Format(UNCHANGED, ['{"text":"B: no field row with FIELD_KIND = 1; regions left unchanged"}'])).Agreement = agrNotChecked, 'no row');
end;

procedure TDLV314VerdictTest.R5_MissingUnits;
const
  PLAN = '{"units":[{"file":"c\\uA.PAS","kind":"unchanged"}],"skipped":[%s]}';
  NO_FILE = '{"text":"c\\%s: file does not exist"}';
var
  VPart: TFrAgreementPart;
begin
  VPart := OrmPart(Format(PLAN, [Format(NO_FILE, ['iB.PAS']) + ',' + Format(NO_FILE, ['uB.PAS']) + ',' + Format(NO_FILE, ['uA_CLIENT.PAS'])]));
  Assert.IsTrue(VPart.Agreement = agrClean, 'never generated');
  Assert.AreEqual<Integer>(1, Length(VPart.Notes));
  Assert.Contains(VPart.Notes[0], 'iB, uB, uA_CLIENT');
  VPart := OrmPart(Format(PLAN, [Format(NO_FILE, ['iA.PAS'])]));
  Assert.IsTrue(VPart.Agreement = agrDiffer, 'half a pair');
  Assert.AreEqual('orm-unit-missing', VPart.Differences[0].Code);
end;

{ TDLV314CheckAllTest }

procedure TDLV314CheckAllTest.SetupFixture;
begin
  if TScratchFb.Available then
    FFb := TScratchFb.Create('v314checkall');
end;

procedure TDLV314CheckAllTest.TearDownFixture;
begin
  FreeAndNil(FFb);
end;

procedure TDLV314CheckAllTest.Expect(pCode: Integer; const pRun: TDLProcResult; const pTexts: TArray<string>);
var
  VText: string;
begin
  Assert.AreEqual<Integer>(pCode, pRun.ExitCode, pRun.Both);
  for VText in pTexts do
    Assert.Contains(pRun.Both, VText);
  Assert.DoesNotContain(pRun.Both, PW);
end;

function TDLV314CheckAllTest.Check(const pArgs: TArray<string>): TDLProcResult;
begin
  Result := FFb.Repo(['check-all', '--repo', R_FILE] + pArgs);
end;

function TDLV314CheckAllTest.Everything: TArray<string>;
begin
  Result := ['--connection', FFb.Connection(DB), '--dfm', 'uOpen.dfm', '--code-dir', 'code', '--unit-file', 'code\uFieldRegistry.pas'];
end;

procedure TDLV314CheckAllTest.Setup;
var
  VName: string;
begin
  if FFb = nil then
    Assert.Pass('SKIP no Firebird 4 on this machine');
  FFb.NewWork;
  TDirectory.CreateDirectory(FFb.P('code'));
  for VName in ['uOpen.dfm', 'uOpen.pas'] do
    TFile.Copy(TDLPaths.Repo('tests\fixtures\fieldrepo\flow3131\' + VName), FFb.P(VName));
  FFb.Make(DB, TABLES);
  Expect(0, FFb.Repo(['init', '--repo', R_FILE]), []);
  Expect(0, FFb.Repo(['seed-fb', '--repo', R_FILE, '--connection', FFb.Connection(DB), '--apply']), []);
  Expect(0, FFb.Repo(['read-dfm', '--repo', R_FILE, '--dfm', 'uOpen.dfm', '--direction', 'dfm-to-repo', '--apply']), []);
  Expect(0, FFb.Repo(['gen-orm', '--repo', R_FILE, '--code-dir', 'code', '--table', 'ORDERS', '--base-units', 'on', '--save', '--apply']), []);
  Expect(0, FFb.Repo(['gen-const', '--repo', R_FILE, '--output', 'code\uFieldRegistry.pas']), []);
end;

{ Every file of the work folder but the database (Firebird writes its own transaction counters) with its hash. }
function Fingerprint(const pDir: string): string;
var
  VFile: string;
begin
  Result := '';
  for VFile in TDirectory.GetFiles(pDir, '*.*', TSearchOption.soAllDirectories) do
    if not EndsText('.fdb', VFile) then
      Result := Result + VFile + '=' + THashSHA2.GetHashStringFromFile(VFile) + #10;
end;

procedure TDLV314CheckAllTest.C1_Clean;
var
  VBefore: string;
begin
  VBefore := Fingerprint(FFb.P(''));
  Expect(0, Check(Everything), ['repository: clean', 'database: clean, 7 columns', 'forms: clean', 'units: clean, 3 units',
    'no such generated unit, so nothing to compare: iPLAIN, uPLAIN', 'result: clean']);
  Assert.AreEqual(VBefore, Fingerprint(FFb.P('')), 'read only');
end;

procedure TDLV314CheckAllTest.C2_DatabaseThenUnits;
begin
  FFb.Sql(DB, 'ALTER TABLE ORDERS ADD NOTE VARCHAR(20);'#10'ALTER TABLE ORDERS ALTER COLUMN QTY TYPE BIGINT;');
  Expect(1, Check(Everything), ['only-in-database DL_FIELDS_INFO ORDERS|NOTE', 'FIELD_TYPE: repository 8, database 16',
    'units: clean', 'result: DIFFERENCES']);
  Expect(0, FFb.Repo(['refresh-schema', '--repo', R_FILE, '--connection', FFb.Connection(DB), '--apply']), []);
  Expect(1, Check(Everything), ['database: clean', 'orm-unit-changed ' + U_FILE, 'const-unit-stale', 'result: DIFFERENCES']);
end;

procedure TDLV314CheckAllTest.C3_Form;
var
  VText: string;
begin
  VText := TFile.ReadAllText(FFb.P('uOpen.dfm'));
  TFile.WriteAllText(FFb.P('uOpen.dfm'), VText.Replace('''Quantity''', '''Pieces'''), TEncoding.ASCII);
  Expect(1, Check(Everything), ['drift ORDERS|QTY|DISPLAY_LABEL: repository Quantity, forms Pieces (1)', 'database: clean', 'result: DIFFERENCES']);
end;

procedure TDLV314CheckAllTest.C4_CouldNotCheck;
begin
  Expect(2, Check(nil), ['no database was named', 'no form was named', 'no generated unit was named', 'result: COULD NOT CHECK']);
  Expect(2, Check(['--dfm', 'uOpen.dfm;none.dfm', '--skip', 'database,units']), ['forms: COULD NOT CHECK', 'none.dfm']);
  Expect(2, Check(['--connection', FFb.Connection('none.fdb'), '--skip', 'forms,units']), ['database: COULD NOT CHECK']);
  Assert.IsFalse(TFile.Exists(FFb.P('none.fdb')));
  Expect(2, Check(['--connection', FFb.Connection(DB) + ';DriverID=SQLite', '--skip', 'forms,units']), ['DriverID=SQLite is not allowed']);
  Expect(2, FFb.Repo(['check-all', '--repo', 'none.dlrepo']), ['the repository does not exist']);
  Expect(2, FFb.Repo(['check-all']), ['give --repo']);
end;

procedure TDLV314CheckAllTest.C5_Skip;
begin
  Expect(0, Check(['--skip', 'database, forms,units']), ['database: skipped', 'result: clean (not looked at: database, forms, units)']);
  Expect(2, Check(['--skip', 'repository,database,forms,units']), ['result: COULD NOT CHECK']);
  Expect(2, Check(['--skip', 'form']), ['--skip takes repository, database, forms, units, not "form"']);
  Expect(2, Check(Everything + ['--apply']), ['--apply does not belong to repo check-all']);
  Expect(2, Check(Everything + ['--table', 'PLAIN']), ['--table does not belong']);
end;

procedure TDLV314CheckAllTest.C6_Json;

  procedure ExpectJson(pCode: Integer; const pRun: TDLProcResult; const pResult: string);
  var
    VRoot: TJSONValue;
  begin
    Expect(pCode, pRun, []);
    VRoot := TJSONObject.ParseJSONValue(pRun.StdOut);
    try
      Assert.IsNotNull(VRoot, pRun.Both);
      Assert.AreEqual('repo-check-all/1', VRoot.GetValue<string>('schema'));
      Assert.AreEqual(pResult, VRoot.GetValue<string>('result'));
      Assert.AreEqual<Integer>(pCode, VRoot.GetValue<Integer>('exit_code'));
    finally
      VRoot.Free;
    end;
  end;

begin
  ExpectJson(0, Check(Everything + ['--json']), 'clean');
  ExpectJson(2, Check(['--json', '--connection', FFb.Connection('none.fdb')]), 'not-checked');
  ExpectJson(2, FFb.Repo(['check-all', '--json']), 'not-checked');
  FFb.Sql(DB, 'ALTER TABLE ORDERS ADD NOTE VARCHAR(20);');
  ExpectJson(1, Check(Everything + ['--json']), 'differences');
end;

procedure TDLV314CheckAllTest.C7_EditedRegion;
var
  VText: string;
  VPos: Integer;
begin
  VText := TFile.ReadAllText(FFb.P(U_FILE), TEncoding.ANSI);
  { the first line of the body of region 1 }
  VPos := VText.IndexOf(#13#10, VText.IndexOf('DB-RAD 1 hash=')) + 2;
  TFile.WriteAllText(FFb.P(U_FILE), VText.Insert(VPos, '  // by hand'#13#10), TEncoding.ANSI);
  Expect(2, Check(Everything), ['units: COULD NOT CHECK', 'REFUSED', 'result: COULD NOT CHECK']);
end;

procedure TDLV314CheckAllTest.C8_ServerUnit;
begin
  Expect(0, FFb.Repo(['gen-dataservice', '--repo', R_FILE, '--code-dir', 'code', '--server-dir', 'code', '--table', 'ORDERS', '--apply']), []);
  Expect(2, Check(Everything), ['not compared because --server-dir was not given: uORDERS_SERVER.PAS']);
  Expect(0, Check(Everything + ['--server-dir', 'code']), ['units: clean, 4 units']);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV314VerdictTest);
  TDUnitX.RegisterTestFixture(TDLV314CheckAllTest);

end.
