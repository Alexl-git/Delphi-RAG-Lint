unit DLT.T4e2.FieldrepoLookupSource;

/// <summary>Twin of run_fieldrepo_lookup_source.ps1 : LookupSourceTests.exe (lookup source resolver) over an engine index of the index-basic fixture, plus the six repo lookup-source CLI checks; 13 checks -> 13 tests.</summary>
/// <remarks>Port of run_fieldrepo_lookup_source.ps1 (DTEST4E slice 2): the build goes through the dcc gate (DLT.T4e.Dcc), each check of the runner is one test (id = the runner's check name), a later check after a failed fatal one is red with "not reached". Category t4e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_fieldrepo_lookup_source.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e2')]
  TDLT4e2FieldrepoLookupSourceTest = class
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
    procedure T4e2FieldrepoLookupSourceCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  System.JSON,
  DLT.T4e2.Common;

const
  CHECKS: array[0..12] of string = (
    'the test runner builds (gated dcc)', 'the test exe exists', 'the engine exists', 'the fixture index was built',
    'no SKIP line', 'a SUMMARY line (the runner crashed)', 'exit 0 and fail=0',
    'CLI form + index: PROVED dmMain.qryUnits, exit 0', 'CLI form + index: qryLocal filtered',
    'CLI json: schema lookup-source/1, status proved, checked',
    'CLI no index: BLOCKED and --fail-on ranked -> exit 2', 'CLI --table UNITS: 2 holders', 'CLI no --table/--form/--tables: exit 1');

procedure Run(pSeq: TT4e2Seq; const pWork: string);
begin
  var Exe: string:= TDLPaths.Repo('tests\fieldrepo\LookupSourceTests.exe');
  if not TT4e2.Build(pSeq, 'build\_build_fieldrepo_lookupsrc_tests_local.bat', [], '\[dcc\w*\] Error|: error ', Exe) then
    Exit;
  if not TT4e2.ExeThere(pSeq, Exe) then
    Exit;
  if not pSeq.Add(TDLPaths.EngineExe <> '', 'engine not found', True) then
    Exit;
  var Fix: string:= TDLPaths.Repo('tests\fixtures\fieldrepo\lookupsrc\index-basic');
  var Db: string:= TPath.Combine(pWork, 'index-basic.sqlite');
  TT4e2.Eng(['index', '--project', TPath.Combine(Fix, 'LookupFix.dpr'), '--db', Db], pWork);
  if not pSeq.Add(TFile.Exists(Db), 'the fixture index was not built', True) then
    Exit;
  var R: TDLProcResult:= TT4e2.RunExe(Exe, [Db, Fix], pWork);
  TT4e2.Verdict(pSeq, R, skNone, '', False, '^SUMMARY ');
  if pSeq.Stopped then
    Exit;
  var RepoFile: string:= TPath.Combine(pWork, 'fix.dlrepo');
  var Form: string:= TPath.Combine(Fix, 'forms\uOrders.dfm');
  TT4e2.Eng(['repo', 'init', '--repo', RepoFile], pWork);
  TT4e2.Eng(['repo', 'read-dfm', '--repo', RepoFile, '--dfm', Form, '--direction', 'dfm-to-repo', '--apply'], pWork);
  var O: TDLProcResult:= TT4e2.Eng(['repo', 'lookup-source', '--repo', RepoFile, '--form', Form, '--db', Db], pWork);
  pSeq.Add((O.ExitCode = 0) and TT4e2.Rx(O.StdOut, 'status: PROVED  dmMain\.qryUnits'), O.StdOut);
  pSeq.Add(TT4e2.Rx(O.StdOut, '-  filtered  qryLocal'), O.StdOut);
  O:= TT4e2.Eng(['repo', 'lookup-source', '--repo', RepoFile, '--form', Form, '--db', Db, '--json'], pWork);
  var J: TJSONObject:= TT4e2.JsonObj(O.StdOut);
  try
    pSeq.Add((O.ExitCode = 0) and (TT4e2.JsonStr(J, 'schema') = 'lookup-source/1') and (TT4e2.JsonStr(J, 'lookups[0].resolution.status') = 'proved')
      and (TT4e2.JsonStr(J, 'lookups[0].resolution.checked') = 'true'), O.StdOut);
  finally
    J.Free;
  end;
  O:= TT4e2.Eng(['repo', 'lookup-source', '--repo', RepoFile, '--form', Form, '--fail-on', 'ranked'], pWork);
  pSeq.Add((O.ExitCode = 2) and TT4e2.Rx(O.StdOut, 'status: BLOCKED'), 'rc=' + IntToStr(O.ExitCode));
  O:= TT4e2.Eng(['repo', 'lookup-source', '--repo', RepoFile, '--table', 'UNITS', '--db', Db], pWork);
  pSeq.Add((O.ExitCode = 0) and TT4e2.Rx(O.StdOut, 'repo lookup-source: 2 holders of UNITS'), O.StdOut);
  O:= TT4e2.Eng(['repo', 'lookup-source', '--repo', RepoFile], pWork);
  pSeq.Add(O.ExitCode = 1, 'rc=' + IntToStr(O.ExitCode));
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e2lookupsrc');
  var Seq: TT4e2Seq:= TT4e2Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e2FieldrepoLookupSourceTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e2FieldrepoLookupSourceTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e2FieldrepoLookupSourceTest.T4e2FieldrepoLookupSourceCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e2FieldrepoLookupSourceCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e2FieldrepoLookupSourceTest);

end.