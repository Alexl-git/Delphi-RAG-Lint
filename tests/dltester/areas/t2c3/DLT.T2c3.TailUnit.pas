unit DLT.T2c3.TailUnit;

/// <summary>`convert-apply` honours the tail units of a `#convert` rule (E-CONVERT-TAIL-UNIT): every
/// tail unit of a rule that converted something in the unit is added to the uses clause once
/// (case-insensitive); a rule that converts nothing here adds nothing.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_tail_unit.ps1 (9 checks -> 9 tests, same
/// fixtures, same assertions; the fixtures are tiny and written from text in the unit, the unit
/// under conversion is restored between scenarios exactly like the runner's Fresh). Category t2c3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_convert_apply_tail_unit.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c3')]
  TDLT2c3TailUnitTest = class
  strict private
    FWork: string;
    FDb: string;
    FOrig: string;
    FIndexOk: Boolean;
    FDCode: Integer;
    FDOut: string;
    FDryUntouched: Boolean;
    FBCode: Integer;
    FBOut: string;
    FBText: string;
    FC1Uses: string;
    FC1Out: string;
    FC2Uses: string;
    FC2Out: string;
    FC3Text: string;
    function P(const pName: string): string;
    procedure W(const pName, pText: string);
    function Get(const pName: string): string;
    class function UsesLine(const pText: string): string;
    function Apply(const pRules: string; pWrite: Boolean; out pOut: string): Integer;
    procedure Fresh;
    procedure Reindex;
  public
    /// <summary>Writes the fixture and runs the dry run and the four --apply scenarios once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the fixture index was built.</summary>
    [Test] procedure V_IndexBuilt;
    /// <summary>D1: dry run exit 0, LibNew and Extra planned as adds.</summary>
    [Test] procedure D1_DryRunPlansBothAdds;
    /// <summary>D2: the dry run wrote nothing.</summary>
    [Test] procedure D2_DryRunWroteNothing;
    /// <summary>B1: --apply exit 0.</summary>
    [Test] procedure B1_ApplyExit0;
    /// <summary>B2: the interface uses holds LibNew and Extra, not LibOld.</summary>
    [Test] procedure B2_UsesHoldsLibNewAndExtra;
    /// <summary>B3: Extra appears once.</summary>
    [Test] procedure B3_ExtraOnce;
    /// <summary>C1: control, no tail unit in the rule: LibNew lands, Extra does not.</summary>
    [Test] procedure C1_ControlNoTailUnit;
    /// <summary>C2: control, a rule that converts nothing adds no tail (Extra2 absent), Extra lands.</summary>
    [Test] procedure C2_ControlUnmatchedRuleAddsNothing;
    /// <summary>C3: a tail unit named twice (case differs) is added once.</summary>
    [Test] procedure C3_TailNamedTwiceAddedOnce;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.T2c3.Common,
  DLT.WorkDir;

function TDLT2c3TailUnitTest.P(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

procedure TDLT2c3TailUnitTest.W(const pName, pText: string);
begin
  TCA.Write(P(pName), pText);
end;

function TDLT2c3TailUnitTest.Get(const pName: string): string;
begin
  Result:= TCA.Text(P(pName));
end;

class function TDLT2c3TailUnitTest.UsesLine(const pText: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, '\buses\s+(.*?);', [roIgnoreCase, roSingleLine]);
  Result:= if M.Success then TRegEx.Replace(M.Groups[1].Value, '\s+', ' ') else '<none>';
end;

function TDLT2c3TailUnitTest.Apply(const pRules: string; pWrite: Boolean; out pOut: string): Integer;
begin
  var A: TArray<string>:= ['convert-apply', '--unit', P('F1.pas'), '--rules', P(pRules), '--db', FDb];
  if pWrite then
    A:= A + ['--apply', '--no-backup', '--no-reindex'];
  var R: TDLRunResult:= TCA.Run(A, FWork);
  pOut:= R.Both.Replace(#13#10, #10);
  Result:= R.ExitCode;
end;

procedure TDLT2c3TailUnitTest.Reindex;
begin
  TCA.Run(['index', '--project', P('P.dpr'), '--db', FDb], FWork);
end;

procedure TDLT2c3TailUnitTest.Fresh;
begin
  W('F1.pas', FOrig.Replace(#13#10, #10));
  W('F1.dfm', 'object F1: TF1'#10'  object b1: TOldBtn'#10'  end'#10'end'#10);
  Reindex;
end;

procedure TDLT2c3TailUnitTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-tailunit');
  W('LibOld.pas', 'unit LibOld;'#10#10'interface'#10#10'uses'#10'  Classes;'#10#10'type'#10'  TOldBtn = class(TComponent)'#10'  end;'#10 +
    '  TUnusedBtn = class(TComponent)'#10'  end;'#10#10'implementation'#10#10'end.'#10);
  W('LibNew.pas', 'unit LibNew;'#10#10'interface'#10#10'uses'#10'  Classes;'#10#10'type'#10'  TNewBtn = class(TComponent)'#10'  end;'#10 +
    '  TOtherBtn = class(TComponent)'#10'  end;'#10#10'implementation'#10#10'end.'#10);
  W('Extra.pas', 'unit Extra;'#10#10'interface'#10#10'implementation'#10#10'end.'#10);
  W('Extra2.pas', 'unit Extra2;'#10#10'interface'#10#10'implementation'#10#10'end.'#10);
  W('F1.pas', 'unit F1;'#10#10'interface'#10#10'uses'#10'  Classes, LibOld;'#10#10'type'#10'  TF1 = class(TComponent)'#10'    b1: TOldBtn;'#10 +
    '  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10);
  W('F1.dfm', 'object F1: TF1'#10'  object b1: TOldBtn'#10'  end'#10'end'#10);
  W('P.dpr', 'program P;'#10#10'uses'#10'  LibOld, LibNew, Extra, Extra2, F1;'#10#10'begin'#10'end.'#10);
  W('a.rules', '#convert TOldBtn -> TNewBtn, LibNew, Extra'#10'#unuse LibOld'#10);
  W('b.rules', '#convert TOldBtn -> TNewBtn, LibNew'#10'#unuse LibOld'#10);
  W('c.rules', '#convert TOldBtn -> TNewBtn, LibNew, Extra'#10'#convert TUnusedBtn -> TOtherBtn, Extra2'#10'#unuse LibOld'#10);
  W('d.rules', '#convert TOldBtn -> TNewBtn, LibNew, extra, Extra'#10'#unuse LibOld'#10);
  FDb:= P('t.sqlite');
  Reindex;
  FIndexOk:= TFile.Exists(FDb);
  FOrig:= Get('F1.pas');
  // dry run
  FDCode:= Apply('a.rules', False, FDOut);
  FDryUntouched:= Get('F1.pas') = FOrig;
  // bytes
  FBCode:= Apply('a.rules', True, FBOut);
  FBText:= Get('F1.pas');
  // controls: a fresh unit each time
  Fresh;
  var O: string;
  Apply('b.rules', True, O);
  FC1Uses:= UsesLine(Get('F1.pas'));
  FC1Out:= FC1Uses + O;
  Fresh;
  Apply('c.rules', True, O);
  FC2Uses:= UsesLine(Get('F1.pas'));
  FC2Out:= FC2Uses + O;
  Fresh;
  Apply('d.rules', True, O);
  FC3Text:= Get('F1.pas');
end;

procedure TDLT2c3TailUnitTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3TailUnitTest.V_IndexBuilt;
begin
  Assert.IsTrue(FIndexOk, 'index database t.sqlite');
end;

procedure TDLT2c3TailUnitTest.D1_DryRunPlansBothAdds;
begin
  Assert.AreEqual(0, FDCode, FDOut);
  Assert.IsTrue(TCA.Rx(FDOut, 'add LibNew'), FDOut);
  Assert.IsTrue(TCA.Rx(FDOut, 'add Extra\b'), FDOut);
end;

procedure TDLT2c3TailUnitTest.D2_DryRunWroteNothing;
begin
  Assert.IsTrue(FDryUntouched, 'F1.pas changed by a dry run');
end;

procedure TDLT2c3TailUnitTest.B1_ApplyExit0;
begin
  Assert.AreEqual(0, FBCode, FBOut);
end;

procedure TDLT2c3TailUnitTest.B2_UsesHoldsLibNewAndExtra;
begin
  var U: string:= UsesLine(FBText);
  Assert.IsTrue(TCA.Rx(U, '\bLibNew\b'), U);
  Assert.IsTrue(TCA.Rx(U, '\bExtra\b'), U);
  Assert.IsFalse(TCA.Rx(U, '\bLibOld\b'), U);
end;

procedure TDLT2c3TailUnitTest.B3_ExtraOnce;
begin
  Assert.AreEqual(1, TCA.RxCount(FBText, '\bExtra\b'), FBText);
end;

procedure TDLT2c3TailUnitTest.C1_ControlNoTailUnit;
begin
  Assert.IsTrue(TCA.Rx(FC1Uses, '\bLibNew\b'), FC1Out);
  Assert.IsFalse(TCA.Rx(FC1Uses, '\bExtra\b'), FC1Out);
end;

procedure TDLT2c3TailUnitTest.C2_ControlUnmatchedRuleAddsNothing;
begin
  Assert.IsTrue(TCA.Rx(FC2Uses, '\bExtra\b'), FC2Out);
  Assert.IsFalse(TCA.Rx(FC2Uses, '\bExtra2\b'), FC2Out);
end;

procedure TDLT2c3TailUnitTest.C3_TailNamedTwiceAddedOnce;
begin
  Assert.AreEqual(1, TCA.RxCount(FC3Text, '(?i)\bExtra\b'), FC3Text);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3TailUnitTest);

end.
