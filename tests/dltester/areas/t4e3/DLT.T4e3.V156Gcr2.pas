unit DLT.T4e3.V156Gcr2;

/// <summary>Twin of run_v156_GCR2.ps1 : DfmReadGcr2Tests.exe (U0/U1, built gated) plus repo read-dfm over the GCR2 fixture (module in another folder X0..X5, inherited module datasets I0..I6, dry run D1), source checks S1/S2 and the CONI runner S3; 29 checks -> 29 tests.</summary>
/// <remarks>Port of run_v156_GCR2.ps1 (DTEST4E slice 3): the unit-test exe is built through the dcc gate (DLT.T4e.Dcc) into the scratch folder; the engine is the lane's private copy (TDLPaths.EngineExe) and reads only a scratch .dlrepo. S3 runs the retired run_v156_CONI.ps1 twin (DLT.T4fS10.V156Coni, 42 tests) as a child of this exe with the same engine. Category t4e3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_GCR2.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e3')]
  TDLT4e3V156Gcr2Test = class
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
    procedure T4e3V156Gcr2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e3.Common;

const
  CONI_TIMEOUT_MS = 900000;
  CHECKS: array[0..28] of string = (
    'U0 the unit tests build', 'U1 unit tests', 'the engine exists',
    'X0 the read runs', 'X1 a memory table copied from a module of a subfolder gets its table',
    'X2 a lookup into the module of the subfolder gets its table', 'X4a two DFMs of the used unit: unresolved, warned, not picked',
    'X4b a module whose unit the form does not use is not looked for', 'X4c a used unit without a DFM',
    'X4d a folder whose name starts with __ is not searched (no second dmMod)', 'X5 links summary',
    'X3 a form below the project file finds the module in a sibling folder',
    'X4e without a project file above it a form does not look into a sibling folder', 'X4f ... but it does look into its own subfolders',
    'I0 the read runs', 'I1 an inherited dataset has the ancestor''s table and fields',
    'I1b ... and no "its own properties are in the ancestor''s DFM" for it', 'I2 the SQL the descendant states wins',
    'I3 the calc body comes from the ancestor''s unit', 'I4a the event of an ancestor''s field is read from the ancestor''s unit',
    'I4b the event of an own field is read from the own unit', 'I4c no handler is reported missing',
    'I5a an own dataset of the inherited module is read as before', 'I6 what was followed is a warning',
    'I5b an inherited module without an ancestor stays unresolved, with the reason', 'D1 a dry run writes no byte',
    'S1 the index has no dataset class list of its own', 'S2 the index resolves through SourceOf and FieldSource of read-dfm', 'S3 run_v156_CONI.ps1 passes, I7 included');

var
  GRepo: string;
  GWork: string;
  GOut: string;
  GCode: Integer;

procedure ReadDfm(const pFile: string);
begin
  var R: TDLProcResult:= TT4e3.Eng(['repo', 'read-dfm', '--repo', GRepo, '--dfm', pFile, '--direction', 'dfm-to-repo'], GWork);
  GOut:= R.StdOut;
  GCode:= R.ExitCode;
end;

function Ch(const pPattern: string): Boolean;
begin
  Result:= TT4e3.Cs(GOut, pPattern);
end;

procedure RunConi(pSeq: TT4e3Seq; const pWork: string);
begin
  // 2.2 PSF22A2: run_v156_CONI.ps1 is retired into its twin DLT.T4fS10.V156Coni (42 tests, I7 among them); a child of this exe runs only that unit
  var C: TDLProcResult:= TDLProcess.Run(ParamStr(0), ['--run:DLT.T4fS10.V156Coni', '--exitbehavior:Continue'], pWork, CONI_TIMEOUT_MS);
  var Passed: Integer:= TT4e3.CountLines(C.Both, '^Tests Passed\s*:\s*42\s*$');
  var Bad: Integer:= TT4e3.CountLines(C.Both, '^Tests (Failed|Errored)\s*:\s*[1-9]');
  pSeq.Add((C.ExitCode = 0) and (Passed = 1) and (Bad = 0), Format('exit=%d passed42=%d bad=%d %s', [C.ExitCode, Passed, Bad, TT4e3.LastLine(C.Both, '^Tests (Failed|Errored)')]));
end;

procedure Run(pSeq: TT4e3Seq; const pWork: string);
begin
  GWork:= pWork;
  var FixSrc: string:= TDLPaths.Repo('tests\fixtures\v156\GCR2');
  // ---- part 1 ----
  var UWork: string:= TPath.Combine(pWork, 'unit');
  TDirectory.CreateDirectory(UWork);
  TT4e3.BuildSoft(pSeq, 'build\_build_fieldrepo_gcr2_tests_local.bat', [pWork], 'Error: E\d+');
  var UTest: string:= TPath.Combine(pWork, 'DfmReadGcr2Tests.exe');
  if TFile.Exists(UTest) then
  begin
    var U: TDLProcResult:= TT4e3.RunExe(UTest, [FixSrc, UWork], pWork);
    var Sum: string:= TT4e3.LastLine(U.StdOut, '^Summary: ');
    pSeq.Add((U.ExitCode = 0) and TT4e3.Cs(Sum, 'pass=[1-9]\d* fail=0$'), Sum + ' exit=' + IntToStr(U.ExitCode));
  end
  else
    pSeq.Add(False, 'no test exe');
  // ---- part 2 ----
  if not pSeq.Add(TDLPaths.EngineExe <> '', 'FATAL: exe not found', True) then
    Exit;
  var Fix: string:= TPath.Combine(pWork, 'app');
  TT4e3.CopyTree(FixSrc, Fix);
  GRepo:= TPath.Combine(pWork, 'x.dlrepo');
  TT4e3.Eng(['repo', 'init', '--repo', GRepo], pWork);
  var H0: string:= TT4e3.HashOf(GRepo);

  ReadDfm(TPath.Combine(Fix, 'uForm.dfm'));
  pSeq.Add(GCode = 0, 'exit=' + IntToStr(GCode) + #10 + GOut);
  pSeq.Add(Ch('dataset uForm\.dfm memOrders \(TFDMemTable\) -> ORDERS \(via CopyDataSet dmMod\.tblOrders\): 2 data'), GOut);
  pSeq.Add(Ch('LOCALS\|CUST[^\n]*DESTTABLE=CUSTOMERS') and not Ch('unresolved lookup dataset dmMod\.tblCust'), GOut);
  pSeq.Add(Ch('memTwin \(TFDMemTable\) -> UNRESOLVED \(linked to dmTwin\.tblTwin \(CopyDataSet\), which is no dataset of the form or of a module beside it\)')
    and Ch('warning: uForm\.dfm: 2 DFMs of the used unit uTwin have the root dmTwin \(dm\\uTwin\.dfm, dm2\\uTwin\.dfm\): module not read'), GOut);
  pSeq.Add(Ch('memGhost \(TFDMemTable\) -> UNRESOLVED \(linked to dmGhost\.tblGhost \(CopyDataSet\), which is no dataset of the form or of a module beside it\)'), GOut);
  pSeq.Add(Ch('memGone \(TFDMemTable\) -> UNRESOLVED \(linked to dmGone\.tblGone \(CopyDataSet\), which is no dataset of the form or of a module beside it\)'), GOut);
  pSeq.Add(not Ch('__backup'), GOut);
  pSeq.Add(Ch('(?m)^links: 1 datasets got a source: CopyDataSet 1; 3 unresolved'), GOut);

  ReadDfm(TPath.Combine(Fix, 'sub\uSub.dfm'));
  pSeq.Add(Ch('dataset uSub\.dfm memCust \(TFDMemTable\) -> CUSTOMERS \(via CopyDataSet dmMod\.tblCust\): 1 data'), GOut);

  var Bare: string:= TPath.Combine(pWork, 'l3\l2\bare'); // three folders of its own above sub\: the search for a project file ends inside the scratch folder
  TT4e3.CopyTree(FixSrc, Bare);
  TFile.Delete(TPath.Combine(Bare, 'App.dpr'));
  ReadDfm(TPath.Combine(Bare, 'sub\uSub.dfm'));
  pSeq.Add(Ch('memCust \(TFDMemTable\) -> UNRESOLVED \(linked to dmMod\.tblCust \(CopyDataSet\), which is no dataset of the form or of a module beside it\)'), GOut);
  ReadDfm(TPath.Combine(Bare, 'uForm.dfm'));
  pSeq.Add(Ch('memOrders \(TFDMemTable\) -> ORDERS \(via CopyDataSet dmMod\.tblOrders\)'), GOut);

  ReadDfm(TPath.Combine(Fix, 'inh\uDerived.dfm'));
  pSeq.Add(GCode = 0, 'exit=' + IntToStr(GCode) + #10 + GOut);
  pSeq.Add(Ch('dataset uDerived\.dfm tblOrders \(TFDTable\) -> ORDERS: 4 data, 1 calc'), GOut);
  pSeq.Add(not Ch('tblOrders[^\n]*its own properties are in the ancestor'), GOut);
  pSeq.Add(Ch('dataset uDerived\.dfm qryItems \(TFDQuery\) -> PARTS: 2 data'), GOut);
  pSeq.Add(Ch('(?m)^calc bodies: 1 read, 0 blocked, 0 none') and Ch('ORDERS\|TOTAL[^\n]*\{\{QTY\}\}\.AsInteger \* \{\{PRICE\}\}\.AsFloat'), GOut);
  pSeq.Add(Ch('ORDERS\|QTY[^\n]*pcs'), GOut);
  pSeq.Add(Ch('ORDERS\|NOTE[^\n]*UpperCase'), GOut);
  pSeq.Add(not Ch('does not assign it|not read: '), GOut);
  pSeq.Add(Ch('dataset uDerived\.dfm tblOwn \(TFDTable\) -> OWNED: 1 data'), GOut);
  pSeq.Add(Ch('warning: uDerived\.dfm tblOrders: read from the ancestor uBase\.dfm'), GOut);

  ReadDfm(TPath.Combine(Fix, 'orph\uOrphan.dfm'));
  pSeq.Add(Ch('dataset uOrphan\.dfm tblOrders \(TFDTable\) -> UNRESOLVED \(no TableName and no SQL in the DFM \(inherited: its own properties are in the ancestor''s DFM\)\)'), GOut);
  pSeq.Add(Ch('dry run: nothing written') and (H0 = TT4e3.HashOf(GRepo)), GOut);

  // ---- part 3 ----
  var Src: string:= TFile.ReadAllText(TDLPaths.Repo('src\index\DRagLint.Index.RepoCopy.pas'));
  pSeq.Add(not TT4e3.Rx(Src, 'DATASET_CLASSES\s*:\s*array'), '');
  pSeq.Add(TT4e3.Rx(Src, '\bSourceOf\(') and TT4e3.Rx(Src, '\bFieldSource\(') and not TT4e3.Rx(Src, 'SqlFieldColumn\('), '');
  RunConi(pSeq, pWork);
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e3gcr2');
  var Seq: TT4e3Seq:= TT4e3Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e3V156Gcr2Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e3V156Gcr2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e3V156Gcr2Test.T4e3V156Gcr2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e3V156Gcr2Check', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e3V156Gcr2Test);

end.
