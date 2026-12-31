unit DLT.T4e3.V163Fr3write;

/// <summary>Twin of run_v163_FR3WRITE.ps1 : GridWriteTests.exe (27 FDGP cases) plus repo write-grid into a TFDGPGridTableView (CLI C0..C6) and the written form built (gated) and loaded (F1..F6); 19 checks -> 19 tests.</summary>
/// <remarks>Port of run_v163_FR3WRITE.ps1 (DTEST4E slice 3): both builds go through the dcc gate (DLT.T4e.Dcc), each check of the runner is one test (id = the runner's check name), a later check after a fatal red step ("exit 1" in the runner) is red with "not reached". Needs the FDGridProvider sources (FDGP_ROOT, default C:\Projects\FDGridProvider). The engine is the lane's private copy and writes only scratch forms and a scratch .dlrepo. Category t4e3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_FR3WRITE.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e3')]
  TDLT4e3V163Fr3writeTest = class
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
    procedure T4e3V163Fr3writeCheck(const pId: string);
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
  CHECKS: array[0..18] of string = (
    'FDGridProvider sources are present', 'the test runner builds (gated dcc)', 'the test exe exists',
    'U1 the unit tests pass (SUMMARY fail=0, exit 0)', 'U2 the 27 FDGP cases ran and passed (PM1-PM14, FD1-FD13)', 'the engine exists',
    'C0 the repository of the FDGP fixture rows is made',
    'C1 dry run, no --table: the table from DescribeKey, the FDGP class, 7 TFDGPGridColumn inserts (the stored PRICE column first), none blocked, nothing written',
    'C2 --json: class TFDGPGridTableView, table ORDERS, 8 columns, the text column has its handler, not written',
    'C3 a unit without System.Variants: the two handler columns are blocked naming it, the 5 others are not',
    'C4 --apply: 7 applied, the DFM and the unit written, a backup of each beside it',
    'C5 the written unit: TFDGPGridColumn fields, the macros in the provider dialect, no macro left',
    'C6 a second write has nothing to do',
    'F1 control: the fixture form loads; 1 FDGP column, 2 records attached, no handler ran',
    'F2 the form the CLI wrote compiles and loads: 8 columns',
    'F3 the existing column is as before (class, field, caption, width, editor)',
    'F4 the new columns: TFDGPGridColumn, field, caption, width, the stored editor (DL_GRID_COLUMNS row of fvOrders), published',
    'F5 the unbound columns: no field, their generated handlers are assigned',
    'F6 the generated OnGetDisplayText RUNS on the provider rows: NOTE/QTY of row 1 (n/12), the Null branch of row 2 (-)');

var
  GWork: string;
  GFormBat: string;
  GFix: string;
  GBin: string;
  GRepoFile: string;

function NewForm(const pName: string): string;
begin
  Result:= TPath.Combine(GWork, pName);
  TDirectory.CreateDirectory(Result);
  for var F: string in ['uGridFdgp.dfm', 'uGridFdgp.pas', 'GridFdgpLoad.dpr'] do
    TFile.Copy(TPath.Combine(GFix, F), TPath.Combine(Result, F), True);
end;

function WriteGrid(const pArgs: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['repo', 'write-grid', '--repo', GRepoFile];
  for var S: string in pArgs do
    A:= A + [S];
  Result:= TT4e3.Eng(A, GWork);
end;

function BuildForm(const pDir: string): string;
begin
  var B: TDLProcResult:= TT4eDcc.RunRepoBat(GFormBat, [pDir]);
  if not B.Both.Contains('BUILD_EXITCODE=0') then
    Exit('BUILD FAILED ' + Copy(B.Both, Length(B.Both) - 600, 600));  // dl:ok magic-literal@6cf9, large-magic-number@6cf9 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  Result:= TT4e3.RunExe(TPath.Combine(pDir, 'GridFdgpLoad.exe'), [], GWork).StdOut.Trim;
end;

function Hashes(const pDfm, pPas: string): string;
begin
  Result:= TT4e3.HashOf(pDfm) + TT4e3.HashOf(pPas);
end;

procedure Part2(pSeq: TT4e3Seq);  // dl:ok cyclomatic-complexity@004d -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: one test method replays a whole runner scenario; splitting it would break the 1:1 map to the runner
begin
  GFix:= TDLPaths.Repo('tests\fixtures\fieldrepo\gridfdgp');
  GRepoFile:= TPath.Combine(GWork, 'orders-fdgp.dlrepo');
  var Mk: TDLProcResult:= TT4e3.RunExe(GBin, ['--make-repo-fdgp', GRepoFile], GWork);
  pSeq.Add(TFile.Exists(GRepoFile), Mk.StdOut);
  var Cli: string:= NewForm('cli');
  var Dfm: string:= TPath.Combine(Cli, 'uGridFdgp.dfm');
  var Pas: string:= TPath.Combine(Cli, 'uGridFdgp.pas');
  var H0: string:= Hashes(Dfm, Pas);
  var R: TDLProcResult:= WriteGrid(['--dfm', Dfm, '--to', 'fvOrders']);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, 'write-grid ORDERS -> fvOrders \(TFDGPGridTableView\) in uGridFdgp\.dfm: 7 changes, 0 blocked')  // dl:ok boolean-expression-complexity@5bad -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
    and TT4e3.Rx(R.StdOut, '\[1\] insert uGridFdgp\.dfm fvOrdersPRICE:  -> TFDGPGridColumn PRICE')
    and TT4e3.Rx(R.StdOut, 'OnGetDisplayText = fvOrdersLABEL_TEXTGetDisplayText') and TT4e3.Rx(R.StdOut, 'dry run: nothing written')
    and (Hashes(Dfm, Pas) = H0), R.StdOut);
  R:= WriteGrid(['--dfm', Dfm, '--to', 'fvOrders', '--json']);
  var J: TJSONObject:= TT4e3.JsonObj(R.StdOut);
  try
    pSeq.Add((R.ExitCode = 0) and (J <> nil) and (TT4e3.JsonStr(J, 'class') = 'TFDGPGridTableView') and (TT4e3.JsonStr(J, 'table') = 'ORDERS')  // dl:ok boolean-expression-complexity@5388 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
      and (J.FindValue('columns') is TJSONArray) and (TJSONArray(J.FindValue('columns')).Count = 8)  // dl:ok magic-literal@1e39 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      and (TT4e3.JsonStr(J, 'columns[0].column') = 'fvOrdersQTY') and (TT4e3.JsonStr(J, 'columns[0].new') <> 'true')
      and (TT4e3.JsonStr(J, 'columns[7].events[0].handler') = 'fvOrdersLABEL_TEXTGetDisplayText') and (TT4e3.JsonStr(J, 'written') = 'false'), R.StdOut);
  finally
    J.Free;
  end;
  var Bare: string:= NewForm('bare');
  var BPas: string:= TPath.Combine(Bare, 'uGridFdgp.pas');
  TFile.WriteAllText(BPas, TFile.ReadAllText(BPas).Replace(' System.Variants,', ''), TEncoding.ASCII);
  R:= WriteGrid(['--dfm', TPath.Combine(Bare, 'uGridFdgp.dfm'), '--to', 'fvOrders']);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, '7 changes, 2 blocked') and TT4e3.Rx(R.StdOut, 'System\.Variants'), R.StdOut);
  R:= WriteGrid(['--dfm', Dfm, '--to', 'fvOrders', '--apply']);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, 'applied 7, written 2') and (Length(TDirectory.GetFiles(Cli, '*.before-write-dfm-*')) = 2), R.StdOut);
  var After: string:= TFile.ReadAllText(Pas);
  pSeq.Add(TT4e3.Rx(After, '(?m)^    fvOrdersLABEL_TEXT: TFDGPGridColumn;\r$')
    and After.Contains('TFDGPGridTableView(Sender.GridView).FieldValue(ARecord, ''NOTE'')')
    and After.Contains('TFDGPGridTableView(Sender).FieldValue(AViewInfo.GridRecord, ''QTY'')') and not After.Contains('{{'), After);
  R:= WriteGrid(['--dfm', Dfm, '--to', 'fvOrders']);
  pSeq.Add((R.ExitCode = 0) and TT4e3.Rx(R.StdOut, '0 changes, 0 blocked')
    and TT4e3.Rx(R.StdOut, 'fvOrders has a column for every field and entry of ORDERS already'), R.StdOut);
  // ---- part 3: the written form compiles and LOADS ----
  var Before: string:= BuildForm(NewForm('load0'));
  pSeq.Add(TT4e3.Rx(Before, 'LOADED$') and TT4e3.Rx(Before, '(?m)^fvOrders\|TFDGPGridTableView\|items=1\r?$') and TT4e3.Rx(Before, '(?m)^records=2\r?$')
    and not TT4e3.Rx(Before, '(?m)^  run\|'), Before);
  var Load: string:= BuildForm(Cli);
  pSeq.Add(TT4e3.Rx(Load, 'LOADED$') and TT4e3.Rx(Load, '(?m)^fvOrders\|TFDGPGridTableView\|items=8\r?$'), Load);  // dl:ok duplicate-code@0a24 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
  var Qty: string:= '';
  for var L: string in TT4e3.Lines(Before) do
    if TT4e3.Rx(L, '^  fvOrdersQTY\|') then
      Qty:= Qty + L;  // dl:ok concat-in-loop@3350 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin builds a small fixture text; a TStringBuilder would hide the runner line-by-line shape
  pSeq.Add((Qty <> '') and TT4e3.Rx(Load, TRegEx.Escape(Qty.TrimRight([#13]))), Qty);
  pSeq.Add(TT4e3.Rx(Load, '(?m)^  fvOrdersID\|TFDGPGridColumn\|ID\|caption=Id\|width=(?!40\|)\d+\|editor=\|text=\|draw=\|published=TRUE\r?$')
    and TT4e3.Rx(Load, '(?m)^  fvOrdersPRICE\|TFDGPGridColumn\|PRICE\|caption=Price\|width=72\|editor=TcxSpinEditProperties\|')
    and TT4e3.Rx(Load, '(?m)^  fvOrdersSTATUS_NAME\|TFDGPGridColumn\|STATUS_NAME\|caption=Status\|'), Load);
  pSeq.Add(TT4e3.Rx(Load, '(?m)^  fvOrdersSTATUS_ICON\|TFDGPGridColumn\|\|caption=State\|width=24\|editor=\|text=\|draw=fvOrdersSTATUS_ICONCustomDrawCell\|published=TRUE\r?$')
    and TT4e3.Rx(Load, '(?m)^  fvOrdersLABEL_TEXT\|TFDGPGridColumn\|\|caption=Label\|width=80\|editor=\|text=fvOrdersLABEL_TEXTGetDisplayText\|draw=\|published=TRUE\r?$'), Load);
  pSeq.Add(TT4e3.Rx(Load, '(?m)^  run\|fvOrdersLABEL_TEXT\|n/12\|-\r?$'), Load);
end;

procedure Run(pSeq: TT4e3Seq; const pWork: string);
begin
  GWork:= pWork;
  var Fdgp: string:= GetEnvironmentVariable('FDGP_ROOT');
  if Fdgp = '' then
    Fdgp:= 'C:\Projects\FDGridProvider'; // dl:ok hardcoded-absolute-path@314d -- REVIEWED 2026-12-08 DTEST4E-LINT: the runner's own default when FDGP_ROOT is unset (read-only sources)
  if not pSeq.Add(TFile.Exists(TPath.Combine(Fdgp, 'Source\FDGP.GridView.pas')), 'FDGridProvider sources not found: ' + Fdgp + ' (set FDGP_ROOT)', True) then
    Exit;
  GFormBat:= TDLPaths.Repo('build\_build_fieldrepo_fdgp_form_local.bat');
  GBin:= TPath.Combine(pWork, 'GridWriteTests.exe');  // dl:ok duplicate-code@990f -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
  if not TT4e3.Build(pSeq, 'build\_build_fieldrepo_gridwrite_tests_local.bat', [pWork], '\[dcc\w*\] Error|: error ', '') then
    Exit;
  if not TT4e3.ExeThere(pSeq, GBin) then
    Exit;
  var U: TDLProcResult:= TT4e3.RunExe(GBin, [TDLPaths.Repo('tests\fixtures\fieldrepo\gridwrite')], pWork);
  var Sum: string:= TT4e3.LastLine(U.StdOut, '^SUMMARY ');
  pSeq.Add((U.ExitCode = 0) and (Sum <> '') and TT4e3.Rx(Sum, 'fail=0\b'), Sum + ' exit=' + IntToStr(U.ExitCode) + ' ' + TT4e3.LastLine(U.StdOut, '^FAIL|^SKIP'));
  var Own: Integer:= TT4e3.CountLines(U.StdOut, '^PASS (PM|FD)\d+ ');
  pSeq.Add(Own = 27, 'PASS PM/FD lines: ' + IntToStr(Own)); // dl:ok magic-literal@33df, large-magic-number@33df -- REVIEWED 2026-12-08 DTEST4E-LINT: the runner asserts exactly 27 FDGP cases (PM1-PM14, FD1-FD13); REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  if not pSeq.Add(TDLPaths.EngineExe <> '', 'engine not found', True) then
    Exit;
  Part2(pSeq);
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e3fr3write');
  var Seq: TT4e3Seq:= TT4e3Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e3V163Fr3writeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e3V163Fr3writeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e3V163Fr3writeTest.T4e3V163Fr3writeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e3V163Fr3writeCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e3V163Fr3writeTest);

end.
