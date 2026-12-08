unit DLT.T4e2.V164Fdgpevents;

/// <summary>Twin of run_v164_FDGPEVENTS.ps1 : EventGenTests.exe (13 FG cases) plus repo gen-events into a TFDGPGridTableView (CLI C0..C5) and the generated form built (gated) and loaded (F1..F5); 16 checks -> 16 tests.</summary>
/// <remarks>Port of run_v164_FDGPEVENTS.ps1 (DTEST4E slice 2): the build goes through the dcc gate (DLT.T4e.Dcc), each check of the runner is one test (id = the runner's check name), a later check after a failed fatal one is red with "not reached". Category t4e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v164_FDGPEVENTS.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e2')]
  TDLT4e2V164FdgpeventsTest = class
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
    procedure T4e2V164FdgpeventsCheck(const pId: string);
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
  CHECKS: array[0..15] of string = (
    'FDGridProvider sources are present', 'the test runner builds (gated dcc)', 'the test exe exists',
    'U1 the unit tests: no FAIL / SKIP, fail=0, the 13 FG cases passed', 'the engine exists',
    'C0 the repository of the FDGP rows is made', 'C1 dry run, no --table: 5 changes / 2 blocked, QTY handler, PRICE remark, nothing written',
    'C2 --json: class TFDGPGridTableView, layout DBTable, table ORDERS, 3 handlers', 'C3 --apply: 3 applied, the DFM and the unit written, a backup of each',
    'C4 a second run adds nothing: 2 changes, both blocked, no file changed', 'C5 a TcxGrid is still refused: exit 1',
    'F1 control: the fixture form loads with 2 records', 'F2 the form the CLI wrote compiles and loads', 'F3 QTY: the generated OnGetDisplayText RUNS',

    'F4 NOTE: the generated OnGetDataText RUNS through the record index', 'F5 PRICE keeps its hand-written handler; ID has none');

var
  GFormBat: string;
  GFix: string;

function NewForm(const pWork, pName: string): string;
begin
  Result:= TPath.Combine(pWork, pName);
  TDirectory.CreateDirectory(Result);
  for var F: string in ['uEventGenFdgp.dfm', 'uEventGenFdgp.pas', 'EventGenFdgpLoad.dpr'] do
    TFile.Copy(TPath.Combine(GFix, F), TPath.Combine(Result, F), True);
end;

function BuildForm(const pDir, pWork: string): string;  // dl:ok duplicate-code@769f -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  var B: TDLProcResult:= TT4eDcc.RunRepoBat(GFormBat, [pDir]);
  if not B.Both.Contains('BUILD_EXITCODE=0') then
    Exit('BUILD FAILED ' + Copy(B.Both, Length(B.Both) - 600, 600));  // dl:ok magic-literal@6cf9, large-magic-number@6cf9 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  Result:= TT4e2.RunExe(TPath.Combine(pDir, 'EventGenFdgpLoad.exe'), [], pWork).StdOut.Trim;
end;

procedure Run(pSeq: TT4e2Seq; const pWork: string);  // dl:ok cyclomatic-complexity@6f44 -- REVIEWED 2026-12-07 TWINLINT: linear test runner: one step list of independent checks over a fixture, not branching logic
begin
  var Fdgp: string:= GetEnvironmentVariable('FDGP_ROOT');
  if Fdgp = '' then
    Fdgp:= 'C:\Projects\FDGridProvider'; // dl:ok hardcoded-absolute-path@314d -- REVIEWED 2026-12-07 TWINLINT: the runner read-only default when the env override is unset; the test is skipped when absent
  if not pSeq.Add(TFile.Exists(TPath.Combine(Fdgp, 'Source\FDGP.GridView.pas')), 'FDGridProvider sources not found: ' + Fdgp, True) then
    Exit;
  GFormBat:= TDLPaths.Repo('build\_build_fieldrepo_eventgen_fdgp_form_local.bat');
  GFix:= TDLPaths.Repo('tests\fixtures\fieldrepo\eventgen-fdgp');
  var Out: string:= TPath.Combine(pWork, 'out');
  TDirectory.CreateDirectory(Out);
  var Exe: string:= TPath.Combine(Out, 'EventGenTests.exe');
  if not TT4e2.Build(pSeq, 'build\_build_fieldrepo_eventgen_tests_local.bat', [Out], '\[dcc\w*\] Error|: error ', '') then
    Exit;
  if not TT4e2.ExeThere(pSeq, Exe) then
    Exit;
  var R: TDLProcResult:= TT4e2.RunExe(Exe, [TDLPaths.Repo('tests\fixtures\fieldrepo\eventgen')], pWork);
  var Sum: string:= TT4e2.LastLine(R.StdOut, '^SUMMARY ');
  pSeq.Add((R.ExitCode = 0) and (Sum <> '') and TT4e2.Rx(Sum, 'fail=0\b') and (TT4e2.CountLines(R.StdOut, '^PASS FG\d+') = 13)  // dl:ok magic-literal@13f0 -- REVIEWED 2026-12-07 TWINLINT: test fixture expectation value (count/size/limit) of the checked scenario
    and (TT4e2.CountLines(R.StdOut, '^SKIP') = 0), Sum + ' FG=' + IntToStr(TT4e2.CountLines(R.StdOut, '^PASS FG\d+')));
  if not pSeq.Add(TDLPaths.EngineExe <> '', 'engine not found', True) then
    Exit;
  var RepoFile: string:= TPath.Combine(pWork, 'orders-fdgp.dlrepo');
  var Mk: TDLProcResult:= TT4e2.RunExe(Exe, ['--make-repo-fdgp', RepoFile], pWork);
  pSeq.Add(TFile.Exists(RepoFile), Mk.StdOut);
  var Cli: string:= NewForm(pWork, 'cli');
  var Dfm: string:= TPath.Combine(Cli, 'uEventGenFdgp.dfm');
  var Pas: string:= TPath.Combine(Cli, 'uEventGenFdgp.pas');
  var H0: string:= TT4e2.HashOf(Dfm) + TT4e2.HashOf(Pas);
  var G: TDLProcResult:= TT4e2.Eng(['repo', 'gen-events', '--repo', RepoFile, '--dfm', Dfm, '--to', 'fvOrders'], pWork);
  pSeq.Add((G.ExitCode = 0) and TT4e2.Rx(G.StdOut, 'gen-events ORDERS -> fvOrders \(TFDGPGridTableView, layout DBTable\) in uEventGenFdgp\.dfm: 5 changes, 2 blocked')  // dl:ok boolean-expression-complexity@e7a2 -- REVIEWED 2026-12-07 TWINLINT: test fixture predicate: one flat all-conditions check of a fixture result, splitting it would hide the checked contract
    and TT4e2.Rx(G.StdOut, 'fvOrdersQTYGetDisplayText')
    and TT4e2.Rx(G.StdOut, 'fvOrdersPRICE\.OnGetDisplayText is assigned to fvOrdersPRICEGetDisplayText already: not replaced')
    and TT4e2.Rx(G.StdOut, 'dry run: nothing written') and (H0 = TT4e2.HashOf(Dfm) + TT4e2.HashOf(Pas)), G.StdOut);
  G:= TT4e2.Eng(['repo', 'gen-events', '--repo', RepoFile, '--dfm', Dfm, '--to', 'fvOrders', '--json'], pWork);
  var J: TJSONObject:= TT4e2.JsonObj(G.StdOut);
  try
    var Hd: TJSONValue:= nil;
    if J <> nil then
      Hd:= J.FindValue('handlers');
    pSeq.Add((G.ExitCode = 0) and (J <> nil) and (TT4e2.JsonStr(J, 'class') = 'TFDGPGridTableView') and (TT4e2.JsonStr(J, 'layout') = 'DBTable')  // dl:ok boolean-expression-complexity@1532 -- REVIEWED 2026-12-07 TWINLINT: test fixture predicate: one flat all-conditions check of a fixture result, splitting it would hide the checked contract
      and (TT4e2.JsonStr(J, 'table') = 'ORDERS') and (Hd is TJSONArray) and (TJSONArray(Hd).Count = 3), G.StdOut);  // dl:ok magic-literal@bbf1 -- REVIEWED 2026-12-07 TWINLINT: test fixture expectation value (count/size/limit) of the checked scenario
  finally
    J.Free;
  end;
  G:= TT4e2.Eng(['repo', 'gen-events', '--repo', RepoFile, '--dfm', Dfm, '--to', 'fvOrders', '--apply'], pWork);
  pSeq.Add((G.ExitCode = 0) and TT4e2.Rx(G.StdOut, 'applied 3, written 2') and (Length(TDirectory.GetFiles(Cli, '*.before-write-dfm-*')) = 2), G.StdOut);
  var H1: string:= TT4e2.HashOf(Dfm) + TT4e2.HashOf(Pas);
  G:= TT4e2.Eng(['repo', 'gen-events', '--repo', RepoFile, '--dfm', Dfm, '--to', 'fvOrders', '--apply'], pWork);
  pSeq.Add((G.ExitCode = 0) and TT4e2.Rx(G.StdOut, '2 changes, 2 blocked') and TT4e2.Rx(G.StdOut, 'applied 0, written 0')
    and (H1 = TT4e2.HashOf(Dfm) + TT4e2.HashOf(Pas)), G.StdOut);
  G:= TT4e2.Eng(['repo', 'gen-events', '--repo', RepoFile, '--dfm', Dfm, '--to', 'cxGrid1'], pWork);
  pSeq.Add((G.ExitCode = 1) and TT4e2.Rx(G.StdOut, 'is a TcxGrid, not a TcxGridDBTableView'), G.StdOut);
  var Before: string:= BuildForm(NewForm(pWork, 'load0'), pWork);
  pSeq.Add(TT4e2.Rx(Before, 'LOADED$') and TT4e2.Rx(Before, 'records=2')
    and TT4e2.Rx(Before, '(?m)^  fvOrdersQTY\|text=>x>x\|data=>abc>abc\|draw=\r?$')
    and TT4e2.Rx(Before, '(?m)^  fvOrdersPRICE\|text=fvOrdersPRICEGetDisplayText>hand>hand\|'), Before);
  var After: string:= BuildForm(Cli, pWork);
  pSeq.Add(TT4e2.Rx(After, 'LOADED$'), After);
  pSeq.Add(TT4e2.Rx(After, '(?m)^  fvOrdersQTY\|text=fvOrdersQTYGetDisplayText><12>><3>\|data=>abc>abc\|draw=fvOrdersQTYCustomDrawCell\r?$'), After);
  pSeq.Add(TT4e2.Rx(After, '(?m)^  fvOrdersNOTE\|text=>x>x\|data=fvOrdersNOTEGetDataText>N>-\|draw=\r?$'), After);
  pSeq.Add(TT4e2.Rx(After, '(?m)^  fvOrdersPRICE\|text=fvOrdersPRICEGetDisplayText>hand>hand\|') and TT4e2.Rx(After, '(?m)^  fvOrdersID\|text=>x>x\|data=>abc>abc\|draw=\r?$'), After);
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e2fdgpevents');
  var Seq: TT4e2Seq:= TT4e2Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e2V164FdgpeventsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e2V164FdgpeventsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e2V164FdgpeventsTest.T4e2V164FdgpeventsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e2V164FdgpeventsCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e2V164FdgpeventsTest);

end.