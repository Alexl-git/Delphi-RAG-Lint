unit DLT.T2c3.OnlyType;

/// <summary>`convert-apply --only-type T1,T2`: bare type names select every instance of those
/// #convert From types (nested included), case-insensitively; exclusive with --only (exit 2); an
/// unknown type converts nothing (exit 1) and is reported in only_unmatched[]; capability
/// only_type; and a UTF-8+BOM .dfm is matched by --only at its own encoding.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_only_type.ps1 (11 checks -> 11 tests, same
/// expectations; fixtures in fixtures\only_type, the UTF-8 form is built in the unit). Category t2c3.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>run_convert_apply_only_type.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c3')]
  TDLT2c3OnlyTypeTest = class
  strict private
    FWork: string;
    FDb: string;
    FIndexed: Boolean;
    FCode: array[0..9] of Integer;
    FOut: array[0..9] of string;
    FJ: array[0..9] of TJSONValue;
    FInfo: TJSONValue;
    FDfm: string;
    function P(const pName: string): string;
    procedure Apply(pIdx: Integer; const pUnit: string; const pExtra: array of string);
    class function Arr(pRoot: TJSONValue; const pPath: string): string;
  public
    /// <summary>Stages the fixture, indexes it and runs every scenario once, in the runner's order.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the parsed reports and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the fixture index was built.</summary>
    [Test] procedure V_IndexBuilt;
    /// <summary>C0: control, no filter: exit 0, all four instances convert.</summary>
    [Test] procedure C0_NoFilterAllFour;
    /// <summary>T1: --only-type TSrcLbl converts only lblOne.</summary>
    [Test] procedure T1_OnlyTypeLabel;
    /// <summary>T2: --only-type TSrcBtn converts three buttons incl. the nested one, no label.</summary>
    [Test] procedure T2_OnlyTypeButtonNested;
    /// <summary>T3: case-insensitive, two types: all four convert.</summary>
    [Test] procedure T3_CaseInsensitiveTwoTypes;
    /// <summary>T4: unknown type: nothing converts, exit 1, only_unmatched = [TNoSuch].</summary>
    [Test] procedure T4_UnknownTypeExit1;
    /// <summary>T5: a known and an unknown type: lblOne converts, only_unmatched = [TNoSuch].</summary>
    [Test] procedure T5_MixedKnownUnknown;
    /// <summary>T6: --only-type with --only: exit 2.</summary>
    [Test] procedure T6_ExclusiveWithOnly;
    /// <summary>T7: info --json capabilities.only_type is JSON true.</summary>
    [Test] procedure T7_CapabilityOnlyType;
    /// <summary>T8: --apply --only-type TSrcLbl touches the label only.</summary>
    [Test] procedure T8_ApplyLabelOnly;
    /// <summary>E1a: --only on a UTF-8+BOM .dfm matches the non-ASCII instance name.</summary>
    [Test] procedure E1a_Utf8NameMatched;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.T2c3.Common,
  DLT.WorkDir;

function TDLT2c3OnlyTypeTest.P(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

procedure TDLT2c3OnlyTypeTest.Apply(pIdx: Integer; const pUnit: string; const pExtra: array of string);
begin
  var Args: TArray<string>:= ['convert-apply', '--unit', P(pUnit), '--rules', P('two.rules'), '--db', FDb, '--format', 'json'];
  for var E: string in pExtra do
    Args:= Args + [E];
  var R: TDLRunResult:= TCA.Run(Args, FWork);
  FCode[pIdx]:= R.ExitCode;
  FOut[pIdx]:= R.Both;
  FJ[pIdx].Free;
  FJ[pIdx]:= TCA.Json(R.Both);
end;

class function TDLT2c3OnlyTypeTest.Arr(pRoot: TJSONValue; const pPath: string): string;
begin
  Result:= TCA.Join(TCA.Pluck(pRoot, pPath, ''), ',');
end;

procedure TDLT2c3OnlyTypeTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-onlytype');
  TCA.PutAs(FWork, 'only_type', 'LibT', 'LibT.pas');
  TCA.PutAs(FWork, 'only_type', 'TForm1_pas', 'TForm1.pas');
  TCA.PutAs(FWork, 'only_type', 'TForm1_dfm', 'TForm1.dfm');
  TCA.PutAs(FWork, 'only_type', 'two_rules', 'two.rules');
  FDb:= P('fx.sqlite');
  TCA.Index(FWork, FDb, FWork);
  FIndexed:= TFile.Exists(FDb);
  Apply(0, 'TForm1.pas', []);
  Apply(1, 'TForm1.pas', ['--only-type', 'TSrcLbl']);
  Apply(2, 'TForm1.pas', ['--only-type', 'TSrcBtn']);
  Apply(3, 'TForm1.pas', ['--only-type', 'tsrclbl,TSrcBtn']);
  Apply(4, 'TForm1.pas', ['--only-type', 'TNoSuch']);
  Apply(5, 'TForm1.pas', ['--only-type', 'TSrcLbl,TNoSuch']);
  Apply(6, 'TForm1.pas', ['--only-type', 'TSrcLbl', '--only', 'btnOne']);
  FInfo:= TCA.Json(TCA.Run(['info', '--json'], FWork).Both);
  Apply(7, 'TForm1.pas', ['--only-type', 'TSrcLbl', '--apply']);
  FDfm:= TCA.Text(P('TForm1.dfm'));
  // E1: UTF-8 + BOM form whose instance name holds a non-ASCII letter (U-umlaut)
  var Ue: string:= #$00DC;
  var U8: TEncoding:= TUTF8Encoding.Create(True);
  try
    TFile.WriteAllText(P('U8Form.pas'), ('unit U8Form;'#10#10'interface'#10#10'uses'#10'  Classes, LibT;'#10#10'type'#10 +
      '  TU8Form = class(TComponent)'#10'    btn' + Ue + 'ber: TSrcBtn;'#10'  end;'#10#10'implementation'#10#10 +
      '{$R *.dfm}'#10#10'end.'#10).Replace(#10, #13#10), U8);
    TFile.WriteAllText(P('U8Form.dfm'), ('object U8Form: TU8Form'#10'  object btn' + Ue + 'ber: TSrcBtn'#10 +
      '    Caption = ''Gr' + Ue + 'n'''#10'  end'#10'end'#10).Replace(#10, #13#10), U8);
  finally
    U8.Free;
  end;
  TCA.Index(FWork, FDb, FWork);
  Apply(8, 'U8Form.pas', ['--only', 'btn' + Ue + 'ber']);
end;

procedure TDLT2c3OnlyTypeTest.TearDownFixture;
begin
  for var J: TJSONValue in FJ do
    J.Free;
  FInfo.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3OnlyTypeTest.V_IndexBuilt;
begin
  Assert.IsTrue(FIndexed, 'the fixture index was built');
end;

procedure TDLT2c3OnlyTypeTest.C0_NoFilterAllFour;
begin
  Assert.IsTrue((FCode[0] = 0) and (FJ[0] <> nil) and (TCA.Count(FJ[0], 'converted') = 4), FOut[0]);  // dl:ok magic-literal@1046 -- REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
end;

procedure TDLT2c3OnlyTypeTest.T1_OnlyTypeLabel;
begin
  Assert.IsTrue((FCode[1] = 0) and (FJ[1] <> nil) and (TCA.Count(FJ[1], 'converted') = 1) and
    TCA.Rx(TCA.Str(FJ[1], 'converted[0]'), 'lblOne') and (TCA.Count(FJ[1], 'only_unmatched') = 0), FOut[1]);
end;

procedure TDLT2c3OnlyTypeTest.T2_OnlyTypeButtonNested;
begin
  var NoLbl: Integer:= 0;
  var InCnt: Integer:= 0;
  for var S: string in TCA.Pluck(FJ[2], 'converted', '') do
  begin
    if TCA.Rx(S, 'lblOne') then
      Inc(NoLbl);
    if TCA.Rx(S, 'btnIn') then
      Inc(InCnt);
  end;
  Assert.IsTrue((FCode[2] = 0) and (FJ[2] <> nil) and (TCA.Count(FJ[2], 'converted') = 3) and (NoLbl = 0) and (InCnt = 1), FOut[2]);  // dl:ok magic-literal@0604 -- REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
end;

procedure TDLT2c3OnlyTypeTest.T3_CaseInsensitiveTwoTypes;
begin
  Assert.IsTrue((FCode[3] = 0) and (FJ[3] <> nil) and (TCA.Count(FJ[3], 'converted') = 4), FOut[3]);  // dl:ok magic-literal@31d4 -- REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
end;

procedure TDLT2c3OnlyTypeTest.T4_UnknownTypeExit1;
begin
  Assert.IsTrue((FCode[4] = 1) and (FJ[4] <> nil) and (TCA.Count(FJ[4], 'converted') = 0) and SameText(Arr(FJ[4], 'only_unmatched'), 'TNoSuch'), FOut[4]);
end;

procedure TDLT2c3OnlyTypeTest.T5_MixedKnownUnknown;
begin
  Assert.IsTrue((FCode[5] = 0) and (FJ[5] <> nil) and (TCA.Count(FJ[5], 'converted') = 1) and SameText(Arr(FJ[5], 'only_unmatched'), 'TNoSuch'), FOut[5]);
end;

procedure TDLT2c3OnlyTypeTest.T6_ExclusiveWithOnly;
begin
  Assert.AreEqual(2, FCode[6], FOut[6]);
end;

procedure TDLT2c3OnlyTypeTest.T7_CapabilityOnlyType;
begin
  Assert.IsTrue((FInfo <> nil) and (TCA.Node(FInfo, 'capabilities.only_type') is TJSONTrue), 'capabilities.only_type is JSON true');
end;

procedure TDLT2c3OnlyTypeTest.T8_ApplyLabelOnly;
begin
  Assert.IsTrue((FCode[7] = 0) and TCA.Rx(FDfm, 'lblOne: TDstLbl') and TCA.Rx(FDfm, 'btnOne: TSrcBtn') and
    TCA.Rx(FDfm, 'btnIn: TSrcBtn') and TCA.Rx(FDfm, 'btnTwo: TSrcBtn'), FDfm);
end;

procedure TDLT2c3OnlyTypeTest.E1a_Utf8NameMatched;
begin
  Assert.IsTrue((FJ[8] <> nil) and (TCA.Count(FJ[8], 'only_matched') = 1) and (TCA.Count(FJ[8], 'only_unmatched') = 0), FOut[8]);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3OnlyTypeTest);

end.
