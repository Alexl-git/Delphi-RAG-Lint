unit DLT.T4e2.V156Gcpm;

/// <summary>Twin of run_v156_GCPM.ps1 : GridCopyTests.exe (grid copy model) plus the fixture-form part: the engine-free GridCopyTests --apply writes the copied grid into forms that are built (gated) and loaded, F1..F8; 13 checks -> 13 tests.</summary>
/// <remarks>Port of run_v156_GCPM.ps1 (DTEST4E slice 2): the build goes through the dcc gate (DLT.T4e.Dcc), each check of the runner is one test (id = the runner's check name), a later check after a failed fatal one is red with "not reached". Category t4e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_GCPM.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e2')]
  TDLT4e2V156GcpmTest = class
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
    procedure T4e2V156GcpmCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,

  DLT.T4e2.Common;

const
  CHECKS: array[0..12] of string = (
    'the test runner builds (gated dcc)', 'the test exe exists', 'no SKIP line', 'a SUMMARY line (the runner crashed)', 'exit 0 and fail=0',
    'F1 control: the fixture form loads', 'F2 table view -> banded table view is written: DFM and unit, a backup of each',
    'F3 the written form compiles and loads; the view has its band and the view events', 'F4 the new columns, and the copied handler RUNS on them',
    'F5 the column that was there has the source handler now', 'F6 the source view is as before',
    'F7 a second copy has nothing to do and writes nothing',
    'F8 table view -> card view: written, compiles, loads');

var
  GFormBat: string;
  GFix: string;
  GExe: string;

function NewForm(const pWork, pName: string): string;
begin
  Result:= TPath.Combine(pWork, pName);
  TDirectory.CreateDirectory(Result);
  for var F: string in ['uCopy.dfm', 'uCopy.pas', 'GridCopyLoad.dpr'] do
    TFile.Copy(TPath.Combine(GFix, F), TPath.Combine(Result, F), True);
end;

function BuildForm(const pDir, pWork: string): string;
begin
  var B: TDLProcResult:= TT4eDcc.RunRepoBat(GFormBat, [pDir]);
  if not B.Both.Contains('BUILD_EXITCODE=0') then
    Exit('BUILD FAILED ' + Copy(B.Both, Length(B.Both) - 600, 600));  // dl:ok large-magic-number@6cf9, magic-literal@6cf9 -- REVIEWED 2026-12-07 TWINLINT: test fixture expectation value (count/size/limit) of the checked scenario
  Result:= TT4e2.RunExe(TPath.Combine(pDir, 'GridCopyLoad.exe'), [], pWork).StdOut.Trim;
end;

function CopyGrid(const pDir, pSource, pTarget, pWork: string): string;
begin
  Result:= TT4e2.RunExe(GExe, ['--apply', pDir, pSource, pTarget], pWork).StdOut.Trim;
end;

function Head(const pText: string; pN: Integer): string;
begin
  var L: TArray<string>:= TT4e2.Lines(pText);
  Result:= '';
  for var I: Integer:= 0 to pN - 1 do
    if I < Length(L) then
    Result:= Result + '|' + L[I].TrimRight([#13]);
end;

procedure Run(pSeq: TT4e2Seq; const pWork: string);
begin
  GExe:= TDLPaths.Repo('tests\fieldrepo\GridCopyTests.exe');
  GFormBat:= TDLPaths.Repo('build\_build_fieldrepo_gridcopy_form_local.bat');
  GFix:= TDLPaths.Repo('tests\fixtures\fieldrepo\gridcopy');
  if not TT4e2.Build(pSeq, 'build\_build_fieldrepo_gridcopy_tests_local.bat', [], '\[dcc\w*\] Error|: error ', GExe) then
    Exit;
  if not TT4e2.ExeThere(pSeq, GExe) then
    Exit;
  var R: TDLProcResult:= TT4e2.RunExe(GExe, [], pWork);
  TT4e2.Verdict(pSeq, R, skNone, '', False, '^SUMMARY ');
  if pSeq.Stopped then
    Exit;
  var Before: string:= BuildForm(NewForm(pWork, 'load0'), pWork);
  pSeq.Add(TT4e2.Rx(Before, 'LOADED$') and TT4e2.Rx(Before, '(?m)^bvMain\|TcxGridDBBandedTableView\|items=1\|bands=0\|draw=\|dblclick=tvMainCellDblClick\r?$')
    and TT4e2.Rx(Before, '(?m)^cvMain\|TcxGridDBCardView\|items=0\|bands=none\|draw=\|dblclick=\r?$')
    and TT4e2.Rx(Before, 'bvMainNAME\|TcxGridDBBandedColumn\|Name\|caption=NAME\|band=-1\|editor=\|text=bvMainNAMEGetDisplayText>x\|'), Before);
  var Band: string:= NewForm(pWork, 'band');
  var W: string:= CopyGrid(Band, 'tvMain', 'bvMain', pWork);
  pSeq.Add(TT4e2.Rx(W, 'WRITTEN 2$') and (Length(TDirectory.GetFiles(Band, '*.before-write-dfm-*')) = 2), W);
  var After: string:= BuildForm(Band, pWork);
  pSeq.Add(TT4e2.Rx(After, 'LOADED$') and TT4e2.Rx(After, '(?m)^bvMain\|TcxGridDBBandedTableView\|items=3\|bands=1\|draw=tvMainCustomDrawCell\|dblclick=tvMainCellDblClick\r?$'), After);
  pSeq.Add(TT4e2.Rx(After, '(?m)^  bvMainCODE\|TcxGridDBBandedColumn\|CODE\|caption=Code\|band=0\|editor=TcxComboBoxProperties\|text=tvMainCODEGetDisplayText>\[x\]\|draw=\|published=TRUE\r?$')
    and TT4e2.Rx(After, '(?m)^  bvMainQTY\|TcxGridDBBandedColumn\|QTY\|caption=Quantity\|band=0\|editor=\|text=tvMainCODEGetDisplayText>\[x\]\|draw=tvMainQTYCustomDrawCell\|published=TRUE\r?$'), After);
  pSeq.Add(TT4e2.Rx(After, '(?m)^  bvMainNAME\|TcxGridDBBandedColumn\|Name\|caption=NAME\|band=-1\|editor=\|text=tvMainNAMEGetDisplayText>X\|draw=\|published=TRUE\r?$'), After);
  pSeq.Add(Head(After, 4) = Head(Before, 4), After);  // dl:ok magic-literal@ee00 -- REVIEWED 2026-12-07 TWINLINT: test fixture expectation value (count/size/limit) of the checked scenario
  W:= CopyGrid(Band, 'tvMain', 'bvMain', pWork);
  pSeq.Add(TT4e2.Rx(W, '0 changes, 0 blocked, 0 unchecked') and TT4e2.Rx(W, 'WRITTEN 0$') and (Length(TDirectory.GetFiles(Band, '*.before-write-dfm-*')) = 2), W);
  var Card: string:= NewForm(pWork, 'card');
  W:= CopyGrid(Card, 'tvMain', 'cvMain', pWork);
  After:= BuildForm(Card, pWork);
  pSeq.Add(TT4e2.Rx(W, 'WRITTEN 2$') and TT4e2.Rx(After, 'LOADED$')  // dl:ok boolean-expression-complexity@267a -- REVIEWED 2026-12-07 TWINLINT: test fixture predicate: one flat all-conditions check of a fixture result, splitting it would hide the checked contract
    and TT4e2.Rx(After, '(?m)^cvMain\|TcxGridDBCardView\|items=3\|bands=none\|draw=tvMainCustomDrawCell\|dblclick=tvMainCellDblClick\r?$')
    and TT4e2.Rx(After, '(?m)^  cvMainCODE\|TcxGridDBCardViewRow\|CODE\|caption=Code\|band=none\|editor=TcxComboBoxProperties\|text=tvMainCODEGetDisplayText>\[x\]\|draw=\|published=TRUE\r?$')
    and TT4e2.Rx(After, '(?m)^  cvMainNAME\|TcxGridDBCardViewRow\|NAME\|caption=NAME\|band=none\|editor=\|text=tvMainNAMEGetDisplayText>X\|')
    and TT4e2.Rx(After, '(?m)^  cvMainQTY\|TcxGridDBCardViewRow\|QTY\|caption=Quantity\|.*draw=tvMainQTYCustomDrawCell\|published=TRUE\r?$'), W + #10 + After);
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e2gcpm');
  var Seq: TT4e2Seq:= TT4e2Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e2V156GcpmTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e2V156GcpmTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e2V156GcpmTest.T4e2V156GcpmCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e2V156GcpmCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e2V156GcpmTest);

end.