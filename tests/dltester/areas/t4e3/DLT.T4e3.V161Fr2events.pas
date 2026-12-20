unit DLT.T4e3.V161Fr2events;

/// <summary>Twin of run_v161_FR2EVENTS.ps1 : EventGenTests.exe (unit tests) plus repo gen-events on the eventgen fixture (CLI C0..C13) and the written form built (gated) and loaded (F1..F7); 27 checks -> 27 tests.</summary>
/// <remarks>Port of run_v161_FR2EVENTS.ps1 (DTEST4E slice 3): every compile goes through the dcc gate (DLT.T4e.Dcc), each check of the runner is one test (id = the runner's check name), a check after a fatal red step ("exit" in the runner) is red with "not reached". The engine is the lane's private copy (TDLPaths.EngineExe), always on scratch files.  Category t4e3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v161_FR2EVENTS.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e3')]
  TDLT4e3V161Fr2eventsTest = class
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
    procedure T4e3V161Fr2eventsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.JSON,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e3.Common;

const
  CHECKS: array[0..26] of string = (
    'the test runner builds (gated dcc)',
    'the test exe exists',
    'no SKIP line',
    'a SUMMARY line (the runner did not crash)',
    'unit tests: exit 0 and fail=0',
    'the engine exists',
    'C0 the schema-7 repository of the fixture rows is made',
    'C1 dry run: exit 0, the plan line, 5 changes / 2 blocked, the QTY handler, the PRICE remark, the dry-run line, no file changed',
    'C2 --json: one object; verb, mode dry-run, the same plan, layout, 3 handlers, 5 changes, not written',
    'C3 no --to: exit 2, nothing written',
    'C4 a view the form does not have: exit 1',
    'C5 a component that is no grid view: exit 1',
    'C6 a --select file without the plan line: exit 2, no file changed',
    'C7 a --select file naming a blocked id: exit 2, no file changed',
    'C8 --dry-run wins over --apply',
    'C9 --apply: 3 applied, the DFM and the unit written, a backup of each beside it',
    'C10 the banded view by --select all: layout DBBanded, mode select, 1 applied (OnGetCellHint), written',
    'C11 a second run adds nothing: only the 2 blocked changes, the new handlers reported as assigned, no file changed',
    'C12 a repository that does not exist: exit 1',
    'C13 the layout view: layout DBLayout, both items, 2 applied, OnCustomDrawCell generated',
    'F1 control: the fixture form loads; QTY has no handler, PRICE its hand-written one',
    'F2 the form the CLI wrote compiles and loads',
    'F3 QTY: the generated OnGetDisplayText RUNS (x -> <x>), OnCustomDrawCell assigned',
    'F4 NOTE: the generated OnGetDataText RUNS (abc -> ABC); the blocked OnFooBar left nothing',
    'F5 PRICE keeps its hand-written handler; ID (two bodies, blocked) has none',
    'F6 the banded column: the generated OnGetCellHint RUNS',
    'F7 the layout view: QTY OnCustomDrawCell assigned, NOTE''s generated OnGetDataText RUNS (abc -> ABC)');

var
  GWork: string;
  GFix: string;
  GRepoFile: string;
  GDfm: string;
  GPas: string;

function NewForm(const pName: string): string;
begin
  Result:= TPath.Combine(GWork, pName);
  TDirectory.CreateDirectory(Result);
  for var F: string in ['uEventGen.dfm', 'uEventGen.pas', 'EventGenLoad.dpr'] do
    TFile.Copy(TPath.Combine(GFix, F), TPath.Combine(Result, F), True);
end;

function GenEvents(const pRepo: string; const pArgs: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['repo', 'gen-events', '--repo', pRepo];
  for var S: string in pArgs do
    A:= A + [S];
  Result:= TT4e3.Eng(A, GWork);
end;

function Run1(const pArgs: array of string): TDLProcResult;
begin
  Result:= GenEvents(GRepoFile, pArgs);
end;

function Hashes: string;
begin
  Result:= TT4e3.HashOf(GDfm) + TT4e3.HashOf(GPas);
end;

function PlanOf(const pText: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, '# plan ([0-9a-f]{16})');
  Result:= if M.Success then M.Groups[1].Value else '';  // no plan line: '' (the plan checks then fail)
end;

function BuildForm(const pDir: string): string;
begin
  var B: TDLProcResult:= TT4eDcc.RunRepoBat(TDLPaths.Repo('build\_build_fieldrepo_eventgen_form_local.bat'), [pDir]);
  if not B.Both.Contains('BUILD_EXITCODE=0') then
    Exit('BUILD FAILED ' + Copy(B.Both, Length(B.Both) - 600, 600));  // dl:ok magic-literal@6cf9, large-magic-number@6cf9 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  Result:= TT4e3.RunExe(TPath.Combine(pDir, 'EventGenLoad.exe'), [], GWork).StdOut.Trim;
end;

procedure Part2(pSeq: TT4e3Seq; const pBin: string);  // dl:ok cyclomatic-complexity@39af -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: one test method replays a whole runner scenario; splitting it would break the 1:1 map to the runner
begin
  GFix:= TDLPaths.Repo('tests\fixtures\fieldrepo\eventgen');
  GRepoFile:= TPath.Combine(GWork, 'orders.dlrepo');
  var Mk: TDLProcResult:= TT4e3.RunExe(pBin, ['--make-repo', GRepoFile], GWork);
  pSeq.Add(TFile.Exists(GRepoFile), Mk.StdOut);
  var Cli: string:= NewForm('cli');
  GDfm:= TPath.Combine(Cli, 'uEventGen.dfm');
  GPas:= TPath.Combine(Cli, 'uEventGen.pas');
  var H0: string:= Hashes;
  var R: TDLProcResult:= Run1(['--dfm', GDfm, '--to', 'tvOrders']);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, '(?m)^# plan [0-9a-f]{16}\r?$')  // dl:ok boolean-expression-complexity@d703 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
    and TT4e3.Rx(R.StdOut, 'gen-events ORDERS -> tvOrders \(TcxGridDBTableView, layout DBTable\) in uEventGen\.dfm: 5 changes, 2 blocked')
    and TT4e3.Rx(R.StdOut, 'tvOrdersQTYGetDisplayText')
    and TT4e3.Rx(R.StdOut, 'tvOrdersPRICE\.OnGetDisplayText is assigned to tvOrdersPRICEGetDisplayText already: not replaced')
    and TT4e3.Rx(R.StdOut, 'dry run: nothing written') and (Hashes = H0), R.StdOut);  // dl:ok duplicate-code@f96b -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
  var Plan: string:= PlanOf(R.StdOut);
  R:= Run1(['--dfm', GDfm, '--to', 'tvOrders', '--json']);
  var J: TJSONObject:= TT4e3.JsonObj(R.StdOut);
  try
    pSeq.Add((R.ExitCode = 0) and (J <> nil) and (TT4e3.JsonStr(J, 'verb') = 'gen-events') and (TT4e3.JsonStr(J, 'mode') = 'dry-run')  // dl:ok boolean-expression-complexity@f051 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
      and (TT4e3.JsonStr(J, 'plan') = Plan) and (TT4e3.JsonStr(J, 'form') = 'frmEvents') and (TT4e3.JsonStr(J, 'class') = 'TcxGridDBTableView')
      and (TT4e3.JsonStr(J, 'layout') = 'DBTable') and (TT4e3.JsonStr(J, 'table') = 'ORDERS')
      and (J.FindValue('handlers') is TJSONArray) and (TJSONArray(J.FindValue('handlers')).Count = 3)  // dl:ok magic-literal@7e79 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      and (TT4e3.JsonStr(J, 'handlers[0].handler') = 'tvOrdersQTYGetDisplayText') and (TT4e3.JsonStr(J, 'changeSet.count') = '5')
      and (TT4e3.JsonStr(J, 'changeSet.blocked') = '2') and (TT4e3.JsonStr(J, 'written') = 'false') and (TT4e3.JsonStr(J, 'applied') = '0')
      and (J.FindValue('backups') is TJSONArray) and (TJSONArray(J.FindValue('backups')).Count = 0), R.StdOut);
  finally
    J.Free;
  end;
  R:= Run1(['--dfm', GDfm]);
  pSeq.Add((R.ExitCode = 2) and TT4e3.Rx(R.StdOut, 'give the grid view') and (Hashes = H0), R.StdOut);
  R:= Run1(['--dfm', GDfm, '--to', 'tvNone']);  // dl:ok duplicate-code@f28f -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
  pSeq.Add((R.ExitCode = 1) and TT4e3.Rx(R.StdOut, 'no grid view tvNone'), R.StdOut);
  R:= Run1(['--dfm', GDfm, '--to', 'cxGrid1']);
  pSeq.Add((R.ExitCode = 1) and TT4e3.Rx(R.StdOut, 'is a TcxGrid, not a TcxGridDBTableView'), R.StdOut);
  var Sel: string:= TPath.Combine(GWork, 'noplan.txt');
  TFile.WriteAllText(Sel, '1'#13#10, TEncoding.ASCII);
  R:= Run1(['--dfm', GDfm, '--to', 'tvOrders', '--select', Sel]);
  pSeq.Add((R.ExitCode = 2) and TT4e3.Rx(R.StdOut, 'has no line') and (Hashes = H0), R.StdOut);
  TFile.WriteAllText(Sel, '# plan ' + Plan + #13#10'3'#13#10, TEncoding.ASCII);
  R:= Run1(['--dfm', GDfm, '--to', 'tvOrders', '--select', Sel]);
  pSeq.Add((R.ExitCode = 2) and (Hashes = H0), R.StdOut);
  R:= Run1(['--dfm', GDfm, '--to', 'tvOrders', '--apply', '--dry-run']);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, 'dry run: nothing written') and (Hashes = H0), R.StdOut);
  R:= Run1(['--dfm', GDfm, '--to', 'tvOrders', '--apply']);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, 'applied 3, written 2') and (Length(TDirectory.GetFiles(Cli, '*.before-write-dfm-*')) = 2), R.StdOut);
  R:= Run1(['--dfm', GDfm, '--to', 'bvOrders']);
  var P1: string:= PlanOf(R.StdOut);
  TFile.WriteAllText(Sel, '# plan ' + P1 + #13#10'all'#13#10, TEncoding.ASCII);
  R:= Run1(['--dfm', GDfm, '--to', 'bvOrders', '--select', Sel, '--json']);
  J:= TT4e3.JsonObj(R.StdOut);
  try
    pSeq.Add((R.ExitCode = 0) and (J <> nil) and (TT4e3.JsonStr(J, 'layout') = 'DBBanded') and (TT4e3.JsonStr(J, 'mode') = 'select')  // dl:ok boolean-expression-complexity@96f6 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
      and (TT4e3.JsonStr(J, 'applied') = '1') and (TT4e3.JsonStr(J, 'written') = 'true')
      and (TT4e3.JsonStr(J, 'handlers[0].handler') = 'bvOrdersQTYGetCellHint'), R.StdOut);
  finally
    J.Free;
  end;
  var H1: string:= Hashes;
  R:= Run1(['--dfm', GDfm, '--to', 'tvOrders', '--apply']);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, '2 changes, 2 blocked') and TT4e3.Rx(R.StdOut, 'applied 0, written 0')
    and TT4e3.Rx(R.StdOut, 'tvOrdersQTY\.OnCustomDrawCell is assigned to tvOrdersQTYCustomDrawCell already') and (Hashes = H1), R.StdOut);
  R:= GenEvents(TPath.Combine(GWork, 'none.dlrepo'), ['--dfm', GDfm, '--to', 'tvOrders']);
  pSeq.Add((R.ExitCode = 1) and TT4e3.Rx(R.StdOut, 'does not exist'), R.StdOut);
  R:= Run1(['--dfm', GDfm, '--to', 'lvOrders', '--apply']);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, 'layout DBLayout') and TT4e3.Rx(R.StdOut, 'applied 2, written 2')
    and TT4e3.Rx(R.StdOut, 'lvOrdersQTYCustomDrawCell') and TT4e3.Rx(R.StdOut, 'lvOrdersNOTEGetDataText'), R.StdOut);
  // ---- part 3: the written form compiles, LOADS and its handlers run ----
  var Before: string:= BuildForm(NewForm('load0'));
  pSeq.Add(TT4e3.Rx(Before, 'LOADED$') and TT4e3.Rx(Before, '(?m)^  tvOrdersQTY\|text=>x\|data=>abc\|draw=\|hint=>\r?$')
    and TT4e3.Rx(Before, '(?m)^  tvOrdersPRICE\|text=tvOrdersPRICEGetDisplayText>hand\|')
    and TT4e3.Rx(Before, '(?m)^  lvOrdersQTY\|text=>x\|data=>abc\|draw=\|hint=>\r?$'), Before);
  var After: string:= BuildForm(Cli);
  pSeq.Add(TT4e3.Rx(After, 'LOADED$'), After);
  pSeq.Add(TT4e3.Rx(After, '(?m)^  tvOrdersQTY\|text=tvOrdersQTYGetDisplayText><x>\|data=>abc\|draw=tvOrdersQTYCustomDrawCell\|hint=>\r?$'), After);
  pSeq.Add(TT4e3.Rx(After, '(?m)^  tvOrdersNOTE\|text=>x\|data=tvOrdersNOTEGetDataText>ABC\|draw=\|hint=>\r?$'), After);
  pSeq.Add(TT4e3.Rx(After, '(?m)^  tvOrdersPRICE\|text=tvOrdersPRICEGetDisplayText>hand\|') and TT4e3.Rx(After, '(?m)^  tvOrdersID\|text=>x\|data=>abc\|draw=\|hint=>\r?$'), After);
  pSeq.Add(TT4e3.Rx(After, '(?m)^  bvOrdersQTY\|text=>x\|data=>abc\|draw=\|hint=bvOrdersQTYGetCellHint>qty hint\r?$'), After);
  pSeq.Add(TT4e3.Rx(After, '(?m)^  lvOrdersQTY\|text=>x\|data=>abc\|draw=lvOrdersQTYCustomDrawCell\|hint=>\r?$')
    and TT4e3.Rx(After, '(?m)^  lvOrdersNOTE\|text=>x\|data=lvOrdersNOTEGetDataText>ABC\|draw=\|hint=>\r?$'), After);
end;

procedure Run(pSeq: TT4e3Seq; const pWork: string);
begin
  GWork:= pWork;
  if not TT4e3.Build(pSeq, 'build\_build_fieldrepo_eventgen_tests_local.bat', [pWork], '\[dcc\w*\] Error|: error ', '') then
    Exit;
  var Bin: string:= TPath.Combine(pWork, 'EventGenTests.exe');
  if not TT4e3.ExeThere(pSeq, Bin) then
    Exit;
  var U: TDLProcResult:= TT4e3.RunExe(Bin, [TDLPaths.Repo('tests\fixtures\fieldrepo\eventgen')], pWork);
  if TT4e3.Verdict(pSeq, U, skNone, '', False, '^SUMMARY ') = '' then
    Exit;
  if not pSeq.Add(TDLPaths.EngineExe <> '', 'engine not found', True) then
    Exit;
  Part2(pSeq, Bin);
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e3v161fr2events');
  var Seq: TT4e3Seq:= TT4e3Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e3V161Fr2eventsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e3V161Fr2eventsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e3V161Fr2eventsTest.T4e3V161Fr2eventsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e3V161Fr2eventsCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e3V161Fr2eventsTest);

end.