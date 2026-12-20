unit DLT.T2c3.Batch;

/// <summary>`convert-apply` with several --unit: the apply-batch/1 wrapper, units[] equal to the single
/// runs, one class resolution per batch, refusal and failure not stopping the others (exit = worst),
/// the text-mode sections and summary line, and a read-only unit failing alone.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_batch.ps1 (24 checks -> 24 tests, same expectations;
/// fixtures are the repo's tests\autotest\fixtures\unitrules, copied flat). Category t2c3.</remarks>

interface

uses
  DUnitX.TestFramework,
  System.JSON;

type
  /// <summary>run_convert_apply_batch.ps1 twin.</summary>
  [TestFixture]  // dl:ok god-class@5d13, high-response@5d13 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: one [Test] method per scenario of the area and the fields are the shared run state (fixture tree, engine result, counters) every scenario reads; splitting would copy the setup into several fixtures and detach the scenarios from the twinned runner they mirror; DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2c3')]
  TDLT2c3BatchTest = class
  strict private
    FWork: string;
    FDb: string;
    FInfo, FSa, FSb, FB, FR, FW: TJSONValue;
    FSaCode, FSbCode, FBCode, FRCode, FTCode, FWCode: Integer;
    FSaOut, FSbOut, FBOut, FROut, FTOut, FWOut: string;
    FHs, FHi, FHsAfter, FHiAfter: string;
    FWPasSame, FWDfmSame: Boolean;
    FWBck: Integer;
    FWMix, FWOther: string;
    function P(const pName: string): string;
    function Run(const pUnits: array of string; const pRules: string; const pExtra: array of string; out pOut: string): Integer;
  public
    /// <summary>Copies the fixtures, indexes them and runs every scenario once, in the runner's order.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees parsed reports and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the fixture index was built.</summary>
    [Test] procedure V_IndexBuilt;
    /// <summary>C1: info --json capabilities.batch_units is JSON true.</summary>
    [Test] procedure C1_CapabilityBatchUnits;
    /// <summary>S1: a single --unit still emits a bare apply/1.</summary>
    [Test] procedure S1_SingleApply1;
    /// <summary>S2: single control for the second unit.</summary>
    [Test] procedure S2_SingleControl;
    /// <summary>B1: batch json: one document, schema apply-batch/1.</summary>
    [Test] procedure B1_BatchSchema;
    /// <summary>B2: wrapper keys.</summary>
    [Test] procedure B2_WrapperKeys;
    /// <summary>B3: units[] are apply/1 objects in --unit order.</summary>
    [Test] procedure B3_UnitsOrder;
    /// <summary>B4: units[0] equals the single run of MixForm.pas.</summary>
    [Test] procedure B4_Unit0EqualsSingle;
    /// <summary>B5: units[1] equals the single run of R26Form.pas.</summary>
    [Test] procedure B5_Unit1EqualsSingle;
    /// <summary>B6: the book's classes are resolved once.</summary>
    [Test] procedure B6_ClassesBuiltOnce;
    /// <summary>R1: mixed batch --apply: exit 2, ok=false.</summary>
    [Test] procedure R1_MixedExitWorst;
    /// <summary>R2: counts ok 1, refused 1, failed 1.</summary>
    [Test] procedure R2_Counts;
    /// <summary>R3: units[1] is the Ifdef refusal.</summary>
    [Test] procedure R3_IfdefRefusal;
    /// <summary>R4: units[2] is the missing unit.</summary>
    [Test] procedure R4_MissingUnit;
    /// <summary>R5: SwapIntf.pas was converted.</summary>
    [Test] procedure R5_SwapConverted;
    /// <summary>R6: Ifdef.pas is byte-identical.</summary>
    [Test] procedure R6_IfdefIdentical;
    /// <summary>T1: text batch exit 1.</summary>
    [Test] procedure T1_TextExit;
    /// <summary>T2: one section header per unit, in order.</summary>
    [Test] procedure T2_SectionHeaders;
    /// <summary>T3: the refusal sits in unit 2's section.</summary>
    [Test] procedure T3_RefusedInSection2;
    /// <summary>T4: the summary line.</summary>
    [Test] procedure T4_SummaryLine;
    /// <summary>W1: read-only unit 2: exit 2, one apply-batch/1 with 3 units.</summary>
    [Test] procedure W1_ReadOnlyBatch;
    /// <summary>W2: units[1] names the file and read-only.</summary>
    [Test] procedure W2_ReadOnlyError;
    /// <summary>W3: R26Form untouched, no backup written.</summary>
    [Test] procedure W3_ReadOnlyUntouched;
    /// <summary>W4: units 1 and 3 converted and written.</summary>
    [Test] procedure W4_OthersConverted;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths,
  DLT.T2c3.Common,
  DLT.WorkDir;

function TDLT2c3BatchTest.P(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

function TDLT2c3BatchTest.Run(const pUnits: array of string; const pRules: string; const pExtra: array of string; out pOut: string): Integer;
begin
  var Args: TArray<string>:= TCA.Conv(FWork, pUnits, ['--rules', P(pRules), '--db', FDb]);
  for var E: string in pExtra do
    Args:= Args + [E];
  var R: TDLRunResult:= TCA.Run(Args, FWork);
  pOut:= R.Both;
  Result:= R.ExitCode;
end;

procedure TDLT2c3BatchTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-batch');
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\autotest\fixtures\unitrules')) do
    TDLWorkDir.CopyInto(F, FWork);
  FDb:= P('fx.sqlite');
  TCA.Index(FWork, FDb, FWork);
  FInfo:= TCA.Json(TCA.Run(['info', '--json'], FWork).Both);
  FSaCode:= Run(['MixForm.pas'], 'mixed.rules', ['--format', 'json'], FSaOut);
  FSa:= TCA.Json(FSaOut);
  FSbCode:= Run(['R26Form.pas'], 'mixed.rules', ['--format', 'json'], FSbOut);
  FSb:= TCA.Json(FSbOut);
  FBCode:= Run(['MixForm.pas', 'R26Form.pas'], 'mixed.rules', ['--format', 'json'], FBOut);
  FB:= TCA.Json(FBOut);
  FHs:= TCA.Hash(P('SwapIntf.pas'));
  FHi:= TCA.Hash(P('Ifdef.pas'));
  FRCode:= Run(['SwapIntf.pas', 'Ifdef.pas', 'NoSuchUnit.pas'], 'swap.rules', ['--apply', '--no-backup', '--format', 'json'], FROut);
  FR:= TCA.Json(FROut);
  FHsAfter:= TCA.Hash(P('SwapIntf.pas'));
  FHiAfter:= TCA.Hash(P('Ifdef.pas'));
  FTCode:= Run(['NoOld.pas', 'Ifdef.pas'], 'swap.rules', [], FTOut);
  var Ro: string:= P('R26Form.pas');
  var Hp: string:= TCA.Hash(Ro);
  var Hd: string:= TCA.Hash(P('R26Form.dfm'));
  TFile.SetAttributes(Ro, [TFileAttribute.faReadOnly]);
  try
    FWCode:= Run(['MixForm.pas', 'R26Form.pas', 'R26Other.pas'], 'r26convert.rules', ['--apply', '--format', 'json'], FWOut);
    FW:= TCA.Json(FWOut);
    FWPasSame:= TCA.Hash(Ro) = Hp;
    FWDfmSame:= TCA.Hash(P('R26Form.dfm')) = Hd;
    FWBck:= TCA.FileCount(FWork, 'R26Form.*.BCK*');
    FWMix:= TCA.Text(P('MixForm.pas'));
    FWOther:= TCA.Text(P('R26Other.pas'));
  finally
    TFile.SetAttributes(Ro, []);
  end;
end;

procedure TDLT2c3BatchTest.TearDownFixture;
begin
  FInfo.Free;
  FSa.Free;
  FSb.Free;
  FB.Free;
  FR.Free;
  FW.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3BatchTest.V_IndexBuilt;
begin
  Assert.IsTrue(TFile.Exists(FDb), 'fx.sqlite exists');
end;

procedure TDLT2c3BatchTest.C1_CapabilityBatchUnits;
begin
  Assert.IsNotNull(FInfo, 'info --json parses');
  Assert.IsTrue(TCA.Node(FInfo, 'capabilities.batch_units') is TJSONTrue, 'capabilities.batch_units is JSON true');
end;

procedure TDLT2c3BatchTest.S1_SingleApply1;
begin
  Assert.AreEqual(0, FSaCode, FSaOut);
  Assert.AreEqual('apply/1', TCA.Str(FSa, 'schema'), FSaOut);
end;

procedure TDLT2c3BatchTest.S2_SingleControl;
begin
  Assert.AreEqual(0, FSbCode, FSbOut);
  Assert.AreEqual('apply/1', TCA.Str(FSb, 'schema'), FSbOut);
end;

procedure TDLT2c3BatchTest.B1_BatchSchema;
begin
  Assert.AreEqual(0, FBCode, FBOut);
  Assert.AreEqual('apply-batch/1', TCA.Str(FB, 'schema'), FBOut);
end;

procedure TDLT2c3BatchTest.B2_WrapperKeys;
begin
  Assert.IsNotNull(FB, 'json parses');
  Assert.AreEqual('dry-run', TCA.Str(FB, 'mode'), 'mode');
  Assert.AreEqual('2', TCA.Str(FB, 'units_count'), 'units_count');
  Assert.AreEqual('true', TCA.Str(FB, 'ok'), 'ok');
  Assert.AreEqual('0', TCA.Str(FB, 'exit_code'), 'exit_code');
  Assert.AreEqual('2', TCA.Str(FB, 'ok_count'), 'ok_count');
  Assert.AreEqual('0', TCA.Str(FB, 'refused_count'), 'refused_count');
  Assert.AreEqual('0', TCA.Str(FB, 'failed_count'), 'failed_count');
  Assert.AreEqual(P('mixed.rules'), TCA.Str(FB, 'rules_file'), 'rules_file');
end;

procedure TDLT2c3BatchTest.B3_UnitsOrder;
begin
  Assert.AreEqual(2, TCA.Count(FB, 'units'), FBOut);
  Assert.AreEqual('apply/1', TCA.Str(FB, 'units[0].schema'), 'units[0].schema');
  Assert.AreEqual(P('MixForm.pas'), TCA.Str(FB, 'units[0].unit'), 'units[0].unit');
  Assert.AreEqual(P('R26Form.pas'), TCA.Str(FB, 'units[1].unit'), 'units[1].unit');
end;

procedure TDLT2c3BatchTest.B4_Unit0EqualsSingle;
begin
  Assert.IsNotNull(FSa, 'single run of MixForm.pas printed no JSON');
  Assert.IsNotNull(TCA.Node(FB, 'units[0]'), 'batch has no units[0]: ' + FBOut);
  Assert.AreEqual(FSa.ToString, TCA.Node(FB, 'units[0]').ToString, 'batch units[0] vs single run');
end;

procedure TDLT2c3BatchTest.B5_Unit1EqualsSingle;
begin
  Assert.IsNotNull(FSb, 'single run of R26Form.pas printed no JSON');
  Assert.IsNotNull(TCA.Node(FB, 'units[1]'), 'batch has no units[1]: ' + FBOut);
  Assert.AreEqual(FSb.ToString, TCA.Node(FB, 'units[1]').ToString, 'batch units[1] vs single run');
end;

procedure TDLT2c3BatchTest.B6_ClassesBuiltOnce;
begin
  Assert.IsTrue(StrToIntDef(TCA.Str(FSa, 'classes_built'), 0) > 0, 'single classes_built > 0');
  Assert.AreEqual(TCA.Str(FSa, 'classes_built'), TCA.Str(FB, 'classes_built'), 'batch vs single A');
  Assert.AreEqual(TCA.Str(FSa, 'classes_built'), TCA.Str(FSb, 'classes_built'), 'single A vs single B');
end;

procedure TDLT2c3BatchTest.R1_MixedExitWorst;
begin
  Assert.AreEqual(2, FRCode, FROut);
  Assert.AreEqual('false', TCA.Str(FR, 'ok'), 'ok');
  Assert.AreEqual('2', TCA.Str(FR, 'exit_code'), 'exit_code');
end;

procedure TDLT2c3BatchTest.R2_Counts;
begin
  Assert.AreEqual('1', TCA.Str(FR, 'ok_count'), 'ok_count');
  Assert.AreEqual('1', TCA.Str(FR, 'refused_count'), 'refused_count');
  Assert.AreEqual('1', TCA.Str(FR, 'failed_count'), 'failed_count');
end;

procedure TDLT2c3BatchTest.R3_IfdefRefusal;
begin
  Assert.AreEqual('true', TCA.Str(FR, 'units[1].refused'), 'refused');
  Assert.IsTrue(TCA.Rx(TCA.Str(FR, 'units[1].reason'), 'conditional'), FROut);
end;

procedure TDLT2c3BatchTest.R4_MissingUnit;
begin
  Assert.AreEqual('false', TCA.Str(FR, 'units[2].ok'), 'ok');
  Assert.AreEqual('false', TCA.Str(FR, 'units[2].refused'), 'refused');
  Assert.IsTrue(TCA.Rx(TCA.Str(FR, 'units[2].error'), 'unit not found: .*NoSuchUnit\.pas'), FROut);
end;

procedure TDLT2c3BatchTest.R5_SwapConverted;
begin
  Assert.AreNotEqual(FHs, FHsAfter, 'SwapIntf.pas changed');
end;

procedure TDLT2c3BatchTest.R6_IfdefIdentical;
begin
  Assert.AreEqual(FHi, FHiAfter, 'Ifdef.pas hash');
end;

procedure TDLT2c3BatchTest.T1_TextExit;
begin
  Assert.AreEqual(1, FTCode, FTOut);
end;

procedure TDLT2c3BatchTest.T2_SectionHeaders;
begin
  Assert.IsTrue(TCA.Rx(FTOut, '(?m)^=== unit 1 of 2: ' + TRegEx.Escape(P('NoOld.pas')) + ' ===\r?$'), FTOut);
  Assert.IsTrue(TCA.Rx(FTOut, '(?m)^=== unit 2 of 2: ' + TRegEx.Escape(P('Ifdef.pas')) + ' ===\r?$'), FTOut);
  Assert.IsTrue(FTOut.IndexOf('=== unit 1 of 2') < FTOut.IndexOf('=== unit 2 of 2'), FTOut);
end;

procedure TDLT2c3BatchTest.T3_RefusedInSection2;
begin
  Assert.IsTrue(TCA.Rx(FTOut, '(?m)^REFUSED: .*conditional'), FTOut);
  Assert.IsTrue(FTOut.IndexOf('REFUSED:') > FTOut.IndexOf('=== unit 2 of 2'), FTOut);
end;

procedure TDLT2c3BatchTest.T4_SummaryLine;
begin
  Assert.IsTrue(TCA.Rx(FTOut, '(?m)^batch: 2 unit\(s\) -- 1 ok, 1 refused, 0 failed; classes_built \d+; exit 1\r?$'), FTOut);
end;

procedure TDLT2c3BatchTest.W1_ReadOnlyBatch;
begin
  Assert.AreEqual(2, FWCode, FWOut);
  Assert.AreEqual('apply-batch/1', TCA.Str(FW, 'schema'), FWOut);
  Assert.AreEqual(3, TCA.Count(FW, 'units'), FWOut);  // dl:ok magic-literal@f95e -- REVIEWED 2026-12-03 DTEST2c: expectation literal copied from the old runner's check
  Assert.AreEqual('2', TCA.Str(FW, 'ok_count'), 'ok_count');
  Assert.AreEqual('0', TCA.Str(FW, 'refused_count'), 'refused_count');
  Assert.AreEqual('1', TCA.Str(FW, 'failed_count'), 'failed_count');
  Assert.AreEqual('2', TCA.Str(FW, 'exit_code'), 'exit_code');
end;

procedure TDLT2c3BatchTest.W2_ReadOnlyError;
begin
  Assert.AreEqual('false', TCA.Str(FW, 'units[1].ok'), 'ok');
  Assert.AreEqual('false', TCA.Str(FW, 'units[1].refused'), 'refused');
  Assert.IsTrue(TCA.Rx(TCA.Str(FW, 'units[1].error'), '^cannot write ' + TRegEx.Escape(P('R26Form.pas')) +
    ': the file is read-only -- unit not changed, nothing written$'), FWOut);
end;

procedure TDLT2c3BatchTest.W3_ReadOnlyUntouched;
begin
  Assert.IsTrue(FWPasSame, 'R26Form.pas hash');
  Assert.IsTrue(FWDfmSame, 'R26Form.dfm hash');
  Assert.AreEqual(0, FWBck, 'R26Form backups');
end;

procedure TDLT2c3BatchTest.W4_OthersConverted;
begin
  Assert.IsTrue(TCA.Rx(FWMix, 'btnTop: TDstBtn;'), FWOut);
  Assert.IsTrue(TCA.Rx(FWOther, 'btnOne: TDstBtn;'), FWOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3BatchTest);

end.
