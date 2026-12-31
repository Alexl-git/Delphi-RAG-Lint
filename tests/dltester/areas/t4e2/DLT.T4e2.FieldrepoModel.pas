unit DLT.T4e2.FieldrepoModel;

/// <summary>Twin of run_fieldrepo_model.ps1 : ModelTests.exe plus the engine repo init/restore/check/backup/migrate checks B1..B16 on scratch .dlrepo files; 20 checks -> 20 tests.</summary>
/// <remarks>Port of run_fieldrepo_model.ps1 (DTEST4E slice 2): the build goes through the dcc gate (DLT.T4e.Dcc), each check of the runner is one test (id = the runner's check name), a later check after a failed fatal one is red with "not reached". Category t4e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_fieldrepo_model.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e2')]
  TDLT4e2FieldrepoModelTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner once and records its checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T4e2FieldrepoModelCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  System.JSON,
  DLT.T4e2.Common;

const
  CHECKS: array[0..19] of string = (
    'A0 ModelTests build', 'A1 ModelTests SUMMARY fail=0', 'B0 engine exe exists',
    'B1 repo init creates a schema-10 file', 'B2 restore model_kinds.txt', 'B3 repo check exits 1 with the planted lines',
    'B3b repo check --json is valid, 6 findings', 'B4 repo backup carries the layout-event rows and the exception',
    'B5 restore of a #DLREPO 1 backup into a missing file creates a schema-1 file', 'B6 migrate dry run prints the plan and changes no byte',
    'B7 a #DLREPO 2 backup into a schema-1 file is refused (exit 2)', 'B8 migrate --apply writes the before-migrate backup and reaches schema 15',
    'B9 a second migrate says already at schema 15', 'B10 the migrated golden checks clean',
    'B11 restore of a #DLREPO 2 backup into a missing file creates schema 2', 'B13 a schema-2 file still backs up as #DLREPO 2, byte for byte',
    'B14 v2 -> v15 dry run: plan, no byte changed', 'B15 v2 -> v15 apply: schema 15, the backup is the schema-2 text',
    'B16 restore of a #DLREPO 3 backup into a missing file creates schema 3',
    'B12 the unknown-sub-verb message lists migrate and check');

function Info(const pFile, pWork: string): string;
begin
  Result:= TT4e2.Eng(['repo', 'info', '--repo', pFile], pWork).StdOut;
end;

procedure RunB(pSeq: TT4e2Seq; const pWork: string);  // dl:ok cyclomatic-complexity@2ac2 -- REVIEWED 2026-12-07 TWINLINT: linear test runner: one step list of independent checks over a fixture, not branching logic
begin
  var Fix: string:= TDLPaths.Repo('tests\fixtures\fieldrepo');
  var X: string:= TPath.Combine(pWork, 'x.dlrepo');
  var R: TDLProcResult:= TT4e2.Eng(['repo', 'init', '--repo', X], pWork);
  var I: string:= Info(X, pWork);
  pSeq.Add((R.ExitCode = 0) and TT4e2.Rx(I, 'schema_version: 14') and TT4e2.Rx(I, 'DL_LAYOUT_EVENTS: 0 rows') and TT4e2.Rx(I, 'DL_GRID_COLUMNS: 0 rows'), R.StdOut + I);
  R:= TT4e2.Eng(['repo', 'restore', '--repo', X, '--in', TPath.Combine(Fix, 'model_kinds.txt')], pWork);
  pSeq.Add(R.ExitCode = 0, R.StdOut);
  R:= TT4e2.Eng(['repo', 'check', '--repo', X], pWork);
  pSeq.Add((R.ExitCode = 1) and TT4e2.Rx(R.StdOut, 'kind-flag-mismatch ORDERS.BADFLAG') and TT4e2.Rx(R.StdOut, 'CYC_A -> CYC_B -> CYC_A')  // dl:ok boolean-expression-complexity@b891 -- REVIEWED 2026-12-07 TWINLINT: test fixture predicate: one flat all-conditions check of a fixture result, splitting it would hide the checked contract
    and TT4e2.Rx(R.StdOut, 'WARN lookup-key-not-pk') and TT4e2.Rx(R.StdOut, 'layout-event-unknown-field')
    and TT4e2.Rx(R.StdOut, 'check: 6 findings \(5 errors, 1 warnings\)'), Format('exit=%d'#10'%s', [R.ExitCode, R.StdOut]));
  R:= TT4e2.Eng(['repo', 'check', '--repo', X, '--json'], pWork);
  var J: TJSONObject:= TT4e2.JsonObj(R.StdOut);
  try
    var Fnd: TJSONValue:= nil;
    if J <> nil then
      Fnd:= J.FindValue('findings');
    pSeq.Add((R.ExitCode = 1) and (Fnd is TJSONArray) and (TJSONArray(Fnd).Count = 6) and (TT4e2.JsonStr(J, 'warnings') = '1'), 'exit=' + IntToStr(R.ExitCode));  // dl:ok magic-literal@6a24 -- REVIEWED 2026-12-07 TWINLINT: test fixture expectation value (count/size/limit) of the checked scenario
  finally
    J.Free;
  end;
  var Bk: string:= TPath.Combine(pWork, 'x.txt');
  R:= TT4e2.Eng(['repo', 'backup', '--repo', X, '--output', Bk], pWork);
  var Txt: string:= '';
  if TFile.Exists(Bk) then
    Txt:= TFile.ReadAllText(Bk);
  pSeq.Add((R.ExitCode = 0) and Txt.StartsWith('#DLREPO 14') and Txt.Contains('[DL_LAYOUT_EVENTS ORDERS|PIC|TcxGridDBBandedTableView|OnCustomDrawCell]')
    and Txt.Contains('[DL_EXCEPTIONS r1||ORDERS|PIC|DisplayWidth]'), 'exit=' + IntToStr(R.ExitCode));
  var V1: string:= TPath.Combine(pWork, 'v1.dlrepo');
  R:= TT4e2.Eng(['repo', 'restore', '--repo', V1, '--in', TPath.Combine(Fix, 'golden.dlrepo.txt')], pWork);
  pSeq.Add((R.ExitCode = 0) and TT4e2.Rx(Info(V1, pWork), 'schema_version: 1'), R.StdOut);
  var H1: string:= TT4e2.HashOf(V1);
  R:= TT4e2.Eng(['repo', 'migrate', '--repo', V1], pWork);
  pSeq.Add((R.ExitCode = 0) and TT4e2.Rx(R.StdOut, 'v1 -> v15: add DL_FIELDS_INFO.CALC_BODY, DOMAIN_NAME, CHAR_LENGTH, ONGETTEXT_BODY, ONSETTEXT_BODY, ONVALIDATE_BODY, '
    + 'ONCHANGE_BODY, GRID_DISPLAYTEXT_BODY, GRID_DRAWCELL_BODY, NOTES, DERIVED_KIND, UNBOUND_KIND, LOOKUP_DATASET, LOOKUP_CACHE, FIELD_PROPS, FIELD_POSITION, '
    + 'DEFAULT_SOURCE, COMPUTED_SOURCE, IDENTITY_TYPE, IDENTITY_START, IDENTITY_INCREMENT, FIELD_PRECISION, CHARSET, COLLATION, DB_DESCRIPTION, FIB_VERSION, '
    + 'LONG_LABEL, SENSITIVE, add DL_DATASETS_INFO.FIB_VERSION, add DL_ENUMVALUES.ORDINAL, LEGACY_CODE, CAPTION, IS_FILLER, add DL_ERROR_MESSAGES.FIB_VERSION, widen DL_FIELDS_INFO.DESTTABLE 35 to 68, create DL_LAYOUT_EVENTS, '
    + 'DL_EXCEPTIONS, DL_DOMAINS, DL_CONSTRAINTS, DL_CONSTRAINT_COLUMNS, DL_GENERATORS, DL_GRID_COLUMNS, DL_RELATIONS, DL_RELATION_COLUMNS, DL_FIELD_INPUTS, '
    + 'DL_GRID_CONTAINERS, DL_TABLES_INFO, DL_INDICES, DL_INDEX_SEGMENTS, DL_ENUM_TYPES, DL_DATASET_HOMES, DL_FIELD_PROVENANCE, DL_GRID_VIEW_EVENTS, DL_DATASET_ORIGINS, DL_EVENT_SIDES, DL_DATASET_EVENTS, FIELD_KIND 2 for 0 ISCALCULATED rows, '
    + 'ALIGNMENT -2 to NULL in 0 rows, user_version 15') and (H1 = TT4e2.HashOf(V1)), R.StdOut);
  R:= TT4e2.Eng(['repo', 'restore', '--repo', V1, '--in', TPath.Combine(Fix, 'golden_v2.txt'), '--replace'], pWork);
  pSeq.Add((R.ExitCode = 2) and TT4e2.Rx(R.StdOut, 'migrate first'), Format('exit=%d %s', [R.ExitCode, R.StdOut]));
  R:= TT4e2.Eng(['repo', 'migrate', '--repo', V1, '--apply'], pWork);
  pSeq.Add((R.ExitCode = 0) and TT4e2.Rx(R.StdOut, 'before-migrate backup: ') and TT4e2.Rx(Info(V1, pWork), 'schema_version: 15')
    and (Length(TDirectory.GetFiles(pWork, 'v1.dlrepo.before-migrate-*.txt')) = 1), R.StdOut);
  R:= TT4e2.Eng(['repo', 'migrate', '--repo', V1, '--apply'], pWork);
  pSeq.Add((R.ExitCode = 0) and TT4e2.Rx(R.StdOut, 'already at schema 15'), R.StdOut);
  R:= TT4e2.Eng(['repo', 'check', '--repo', V1], pWork);
  pSeq.Add((R.ExitCode = 0) and TT4e2.Rx(R.StdOut, 'check: clean'), Format('exit=%d %s', [R.ExitCode, R.StdOut]));
  var N2: string:= TPath.Combine(pWork, 'new2.dlrepo');
  R:= TT4e2.Eng(['repo', 'restore', '--repo', N2, '--in', TPath.Combine(Fix, 'golden_v2.txt')], pWork);
  pSeq.Add((R.ExitCode = 0) and TT4e2.Rx(Info(N2, pWork), 'schema_version: 2'), R.StdOut);
  var O2: string:= TPath.Combine(pWork, 'new2.txt');
  TT4e2.Eng(['repo', 'backup', '--repo', N2, '--output', O2], pWork);
  pSeq.Add(TFile.Exists(O2) and (TFile.ReadAllText(O2) = TFile.ReadAllText(TPath.Combine(Fix, 'golden_v2.txt'))), 'backup differs from golden_v2.txt');
  var H2: string:= TT4e2.HashOf(N2);
  R:= TT4e2.Eng(['repo', 'migrate', '--repo', N2], pWork);
  pSeq.Add((R.ExitCode = 0) and TT4e2.Rx(R.StdOut, 'v2 -> v15: add DL_FIELDS_INFO\.ONGETTEXT_BODY, .* create DL_GRID_COLUMNS, DL_RELATIONS, DL_RELATION_COLUMNS, '
    + 'DL_FIELD_INPUTS, DL_GRID_CONTAINERS, DL_TABLES_INFO, DL_INDICES, DL_INDEX_SEGMENTS, DL_ENUM_TYPES, DL_DATASET_HOMES, DL_FIELD_PROVENANCE, DL_GRID_VIEW_EVENTS, DL_DATASET_ORIGINS, DL_EVENT_SIDES, DL_DATASET_EVENTS, ALIGNMENT -2 to NULL in 0 rows, '
    + 'move 0 Field events into columns, derive the side of \d+ events, user_version 15') and (H2 = TT4e2.HashOf(N2)), R.StdOut);
  R:= TT4e2.Eng(['repo', 'migrate', '--repo', N2, '--apply'], pWork);
  var B2: TArray<string>:= TDirectory.GetFiles(pWork, 'new2.dlrepo.before-migrate-*.txt');
  pSeq.Add((R.ExitCode = 0) and TT4e2.Rx(Info(N2, pWork), 'schema_version: 15') and (Length(B2) = 1)
    and (TFile.ReadAllText(B2[0]) = TFile.ReadAllText(TPath.Combine(Fix, 'golden_v2.txt'))), R.StdOut);
  var N3: string:= TPath.Combine(pWork, 'new3.dlrepo');
  R:= TT4e2.Eng(['repo', 'restore', '--repo', N3, '--in', TPath.Combine(Fix, 'golden_v3.txt')], pWork);
  pSeq.Add((R.ExitCode = 0) and TT4e2.Rx(Info(N3, pWork), 'schema_version: 3')
    and TT4e2.Rx(TT4e2.Eng(['repo', 'check', '--repo', N3], pWork).StdOut, 'check: clean'), R.StdOut);
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e2model');
  var Seq: TT4e2Seq:= TT4e2Seq.Create(pRec, CHECKS);
  try
    var Exe: string:= TDLPaths.Repo('tests\fieldrepo\ModelTests.exe');
    var Bat: string:= TDLPaths.Repo('build\_build_fieldrepo_model_tests_local.bat');
    var B: TDLProcResult:= TT4eDcc.RunRepoBat(Bat, []);
    Seq.Add(TT4eDcc.BuildOk(B.Both, ['BUILD_EXITCODE=0'], '\[dcc\w*\] Error|: error '), Copy(B.Both, Length(B.Both) - 1500, 1500));  // dl:ok magic-literal@be36, large-magic-number@be36 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    var Sum: string:= '';
    var Code: Integer:= -1;
    if TFile.Exists(Exe) then
    begin
      var U: TDLProcResult:= TT4e2.RunExe(Exe, [], Fx.Work);
      Code:= U.ExitCode;
      Sum:= TT4e2.LastLine(U.StdOut, '^SUMMARY ');
    end;
    Seq.Add((Code = 0) and TT4e2.Rx(Sum, 'fail=0\b'), Format('exit=%d summary=[%s]', [Code, Sum]));
    if Seq.Add(TDLPaths.EngineExe <> '', 'engine exe missing', True) then
    begin
      RunB(Seq, Fx.Work);
      var R12: TDLProcResult:= TT4e2.Eng(['repo', 'bogus', '--repo', TPath.Combine(Fx.Work, 'x.dlrepo')], Fx.Work);
      Seq.Add((R12.ExitCode = 1) and TT4e2.Rx(R12.StdOut, 'migrate, check'), R12.StdOut);
    end;
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e2FieldrepoModelTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e2FieldrepoModelTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e2FieldrepoModelTest.T4e2FieldrepoModelCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e2FieldrepoModelCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e2FieldrepoModelTest);

end.