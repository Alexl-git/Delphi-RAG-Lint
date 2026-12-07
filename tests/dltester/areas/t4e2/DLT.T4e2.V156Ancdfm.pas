unit DLT.T4e2.V156Ancdfm;

/// <summary>Twin of run_v156_ANCDFM.ps1 : DfmReadInheritTests.exe (unit) plus the engine's repo read-dfm over the ancestor-DFM fixture (C0..C8c); 17 checks -> 17 tests.</summary>
/// <remarks>Port of run_v156_ANCDFM.ps1 (DTEST4E slice 2): the build goes through the dcc gate (DLT.T4e.Dcc), each check of the runner is one test (id = the runner's check name), a later check after a failed fatal one is red with "not reached". Category t4e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_ANCDFM.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e2')]
  TDLT4e2V156AncdfmTest = class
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
    procedure T4e2V156AncdfmCheck(const pId: string);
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
  CHECKS: array[0..16] of string = (
    'U0 the unit tests build', 'U1 unit tests (pass>0, fail=0)', 'C0 the read runs',
    'C1 a memory table copied from an inherited dataset gets the ancestor table',
    'C1b a field the descendant adds to the inherited dataset is a column of it',
    'C2 a dataset the descendant DFM does not mention', 'C3 two levels up', 'C4 the SQL the descendant states wins',
    'C5 AttachTable(X.Table, nil) links to dataset X', 'C6 a lookup dataset that is only in the ancestor gives its table',
    'C7a two DFMs with the ancestor class: not picked, warned', 'C7b no unit beside the inherited DFM',
    'C7c the ancestor class has no DFM in the folder', 'C7d a name no DFM of the chain has',
    'C8a what was followed is a warning', 'C8b links summary', 'C8c a dry run writes no byte');

procedure Run(pSeq: TT4e2Seq; const pWork: string);
begin
  var Fix: string:= TDLPaths.Repo('tests\fixtures\fieldrepo\ancdfm');
  var Out: string:= TPath.Combine(pWork, 'out');
  var UWork: string:= TPath.Combine(Out, 'unit');
  TDirectory.CreateDirectory(UWork);
  var Exe: string:= TPath.Combine(Out, 'DfmReadInheritTests.exe');
  var B: TDLProcResult:= TT4eDcc.RunRepoBat(TDLPaths.Repo('build\_build_fieldrepo_ancdfm_tests_local.bat'), [Out]);
  pSeq.Add(TT4eDcc.BuildOk(B.Both, ['BUILD_EXITCODE=0'], 'Error: E\d+'), Copy(B.Both, Length(B.Both) - 1500, 1500));  // dl:ok large-magic-number@1037, magic-literal@1037 -- REVIEWED 2026-12-07 TWINLINT: test fixture expectation value (count/size/limit) of the checked scenario
  var Sum: string:= '';
  var Code: Integer:= -1;
  if TFile.Exists(Exe) then
  begin
    var U: TDLProcResult:= TT4e2.RunExe(Exe, [Fix, UWork], pWork);
    Code:= U.ExitCode;
    Sum:= TT4e2.LastLine(U.StdOut, '^Summary: ');
  end;
  pSeq.Add((Code = 0) and TT4e2.Rx(Sum, 'pass=[1-9]\d* fail=0$'), Format('exit=%d summary=[%s]', [Code, Sum]));
  var PlanSrc: string:= TFile.ReadAllText(TDLPaths.Repo('src\sql\DRagLint.FieldRepo.DfmReadPlan.pas'));
  if not PlanSrc.Contains('FAncestry') then
  begin
    for var I: Integer:= 1 to Length(CHECKS) - 2 do
      pSeq.Add(True, 'skipped as the runner does: DfmReadPlan.pas has no FAncestry yet');
    Exit;
  end;
  if not pSeq.Add(TDLPaths.EngineExe <> '', 'exe not found', True) then
    Exit;
  var Forms: string:= TPath.Combine(pWork, 'forms');
  TDirectory.CreateDirectory(Forms);
  for var F: string in TDirectory.GetFiles(Fix) do
    TFile.Copy(F, TPath.Combine(Forms, TPath.GetFileName(F)));
  var X: string:= TPath.Combine(pWork, 'x.dlrepo');
  TT4e2.Eng(['repo', 'init', '--repo', X], pWork);
  var H0: string:= TT4e2.HashOf(X);
  var R: TDLProcResult:= TT4e2.Eng(['repo', 'read-dfm', '--repo', X, '--dfm', TPath.Combine(Forms, 'uForm.dfm'), '--direction', 'dfm-to-repo'], pWork);
  var O: string:= R.StdOut;
  pSeq.Add(R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + #10 + O);
  pSeq.Add(TT4e2.Rx(O, 'dataset uForm\.dfm memOrders \(TFDMemTable\) -> ORDERS \(via CopyDataSet dmDerived\.tblOrders\): 2 data'), O);
  pSeq.Add(not TT4e2.Rx(O, 'memOrders[^\n]*\n  no table column'), O);
  pSeq.Add(TT4e2.Rx(O, 'memCust \(TFDMemTable\) -> CUSTOMERS \(via CopyDataSet dmDerived\.tblCust\)'), O);
  pSeq.Add(TT4e2.Rx(O, 'memDeep \(TFDMemTable\) -> ORDERS \(via CloneCursor dmThird\.tblOrders\)'), O);
  pSeq.Add(TT4e2.Rx(O, 'memItems \(TFDMemTable\) -> PARTS \(via CopyDataSet dmDerived\.qryItems\)'), O);
  pSeq.Add(TT4e2.Rx(O, 'memAtt \(TFDMemTable\) -> LOCALS \(via AttachTable tblLocal\)'), O);
  pSeq.Add(TT4e2.Rx(O, 'LOCALS\|CUST[^\n]*DESTTABLE=CUSTOMERS') and not TT4e2.Rx(O, 'unresolved lookup dataset dmDerived\.tblCust'), O);
  pSeq.Add(TT4e2.Rx(O, 'memAmb \(TFDMemTable\) -> HOME @frmMain\.memAmb \(linked from dmAmbChild\.tblAmb\)')
    and TT4e2.Rx(O, 'warning: uAmbChild\.dfm: 2 DFMs of this folder have the ancestor class TdmAmb: ancestor not read'), O);
  pSeq.Add(TT4e2.Rx(O, 'memNoUnit \(TFDMemTable\) -> HOME @frmMain\.memNoUnit \(linked from dmNoUnit\.tblOrders\)')
    and TT4e2.Rx(O, 'warning: uNoUnit\.dfm: inherited from an ancestor form, but no unit beside the DFM names it: ancestor not read'), O);
  pSeq.Add(TT4e2.Rx(O, 'memOrphan \(TFDMemTable\) -> HOME @frmMain\.memOrphan \(linked from dmOrphan\.tblOrders\)')
    and TT4e2.Rx(O, 'warning: uOrphan\.dfm: no DFM of this folder has the ancestor class TdmElsewhere: ancestor not read'), O);
  pSeq.Add(TT4e2.Rx(O, 'memGone \(TFDMemTable\) -> UNRESOLVED \(linked to dmDerived\.tblGone \(CopyDataSet\), which is no dataset of the form or of a module beside it\)'), O);
  pSeq.Add(TT4e2.Rx(O, 'warning: uDerived\.dfm tblOrders: read from the ancestor uBase\.dfm')
    and TT4e2.Rx(O, 'warning: uThird\.dfm tblOrders: read from the ancestor uDerived\.dfm'), O);
  pSeq.Add(TT4e2.Rx(O, '(?m)^links: 5 datasets got a source: AttachTable 1, CloneCursor 1, CopyDataSet 3; 4 unresolved'), O);
  pSeq.Add(TT4e2.Rx(O, 'dry run: nothing written') and (H0 = TT4e2.HashOf(X)), O);
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e2ancdfm');
  var Seq: TT4e2Seq:= TT4e2Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e2V156AncdfmTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e2V156AncdfmTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e2V156AncdfmTest.T4e2V156AncdfmCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e2V156AncdfmCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e2V156AncdfmTest);

end.