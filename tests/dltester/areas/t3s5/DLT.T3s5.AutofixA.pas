unit DLT.T3s5.AutofixA;

/// <summary>Twin of run_v166_AUTOFIX_A.ps1 (lane AUTOFIX-A, 1.66): `lint --fix` for missing-begin-end, redundant-begin-end, pos-arguments-swapped, inherited-without-ancestor and redundant-field-init: the catalog row (fixable), the rule fires on before.pas, the fix writes the unit byte-identical to after.pas, the rule is silent on it, a second fix changes no byte, decline.pas changes no byte and runs no gate; pos-arguments-swapped: refuse.pas fires and --no-compile-gate writes the breaking fix.</summary>
/// <remarks>PARTIAL: 37 of the runner's 59 checks. The checks that need the compile gate (dcc) have no twin: per rule "C proof line" and "C no proof line left" (the gate's proof lines / markers; a vacuous check without the gate), and "F gate refuses: exit 1, REFUSED (not-compiled)" + "F unit byte-identical after the refusal" (the gate must build to refuse), 4 x 5 rules = 20 checks, plus the two "G gate refuses ... (compile-error)" checks of pos-arguments-swapped. The runner's C arm (exit 0, unit byte-identical to after.pas) runs here with --no-compile-gate, which writes the same fix without a build; "D second --fix" also runs ungated (nothing is left to fix). Decline arm E keeps the runner's gated arguments: the refusal is decided before the gate, which the check asserts ("no gate run"). Every engine call is a SPAWNED hermetic engine on an AfDemo scratch copy (DLT.T3s5.Common TAf); no twin runs dcc. Category t3s5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_AUTOFIX_A.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s5')]
  TDLT3s5AutofixATest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per twinned Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1AutofixACheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T3s5.Common;

const
  Rules: array[0..4] of string = ('missing-begin-end', 'redundant-begin-end', 'pos-arguments-swapped', 'inherited-without-ancestor', 'redundant-field-init');

procedure TDLT3s5AutofixATest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s5autofixa');
  try
    var Seq: Integer:= 0;
    for var Rule: string in Rules do
    begin
      var Cnt: Integer;
      var Fixable, Manual: Boolean;
      var Raw: string;
      TAf.RuleRow(Fx, Rule, Cnt, Fixable, Manual, Raw);
      FRec.Add(Rule + ' A rules --json fixable=true', (Cnt = 1) and Fixable, Raw);
      var After: string:= TAf.FixturePath(Rule, 'after');
      // B + C + D
      var C: TAfCopy:= TAf.NewCopy(Fx, Seq, Rule, 'before');
      var N: Integer:= TAf.Found(Fx, C, Rule);
      FRec.Add(Rule + ' B fires on before.pas', N >= 1, 'findings=' + IntToStr(N));
      var R: TDLProcResult:= TAf.Fix(Fx, C, Rule, C.Proj, ['--no-compile-gate']);
      FRec.Add(Rule + ' C exit 0', R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode) + ' ' + R.Both);
      FRec.Add(Rule + ' C unit byte-identical to after.pas', TAf.SameBytes(C.UnitPath, After));
      TAf.Reindex(Fx, C);
      N:= TAf.Found(Fx, C, Rule);
      FRec.Add(Rule + ' D rule silent on the fixed unit', N = 0, 'findings=' + IntToStr(N));
      var H1: TBytes:= TFile.ReadAllBytes(C.UnitPath);
      var R2: TDLProcResult:= TAf.Fix(Fx, C, Rule, C.Proj, ['--no-compile-gate']);
      var B2: TBytes:= TFile.ReadAllBytes(C.UnitPath);
      FRec.Add(Rule + ' D second --fix: exit 0, no byte changed', (R2.ExitCode = 0) and TAf.BytesEq(H1, B2), 'exit ' + IntToStr(R2.ExitCode) + ' ' + R2.Both);
      // E decline
      var D: TAfCopy:= TAf.NewCopy(Fx, Seq, Rule, 'decline');
      var DBefore: TBytes:= TFile.ReadAllBytes(D.UnitPath);
      R:= TAf.Fix(Fx, D, Rule, D.Proj, []);
      var DAfter: TBytes:= TFile.ReadAllBytes(D.UnitPath);
      FRec.Add(Rule + ' E decline.pas: no byte changed, no gate run',
        TAf.BytesEq(DBefore, DAfter) and (not R.Both.Contains('compile gate: build 1')),
        'exit ' + IntToStr(R.ExitCode) + ' ' + R.Both);
    end;
    // pos-arguments-swapped: G (the compile-error refusal needs the gate; fires + the ungated positive control do not)
    var Rule: string:= 'pos-arguments-swapped';
    var G: TAfCopy:= TAf.NewCopy(Fx, Seq, Rule, 'refuse');
    FRec.Add(Rule + ' G refuse.pas fires', TAf.Found(Fx, G, Rule) = 1);
    var Rg: TDLProcResult:= TAf.Fix(Fx, G, Rule, G.Proj, ['--no-compile-gate']);
    FRec.Add(Rule + ' G positive control: --no-compile-gate writes the breaking fix', C4Rx(TT3s5.ReadText(G.UnitPath), 'EndsStr\('';'', pLen\)'), 'exit ' + IntToStr(Rg.ExitCode) + ' ' + Rg.Both);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s5AutofixATest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s5AutofixATest.T1AutofixACheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REG: missing-begin-end A rules --json fixable=true
  //REG: missing-begin-end B fires on before.pas
  //REG: missing-begin-end C exit 0
  //REG: missing-begin-end C unit byte-identical to after.pas
  //REG: missing-begin-end D rule silent on the fixed unit
  //REG: missing-begin-end D second --fix: exit 0, no byte changed
  //REG: missing-begin-end E decline.pas: no byte changed, no gate run
  //REG: redundant-begin-end A rules --json fixable=true
  //REG: redundant-begin-end B fires on before.pas
  //REG: redundant-begin-end C exit 0
  //REG: redundant-begin-end C unit byte-identical to after.pas
  //REG: redundant-begin-end D rule silent on the fixed unit
  //REG: redundant-begin-end D second --fix: exit 0, no byte changed
  //REG: redundant-begin-end E decline.pas: no byte changed, no gate run
  //REG: pos-arguments-swapped A rules --json fixable=true
  //REG: pos-arguments-swapped B fires on before.pas
  //REG: pos-arguments-swapped C exit 0
  //REG: pos-arguments-swapped C unit byte-identical to after.pas
  //REG: pos-arguments-swapped D rule silent on the fixed unit
  //REG: pos-arguments-swapped D second --fix: exit 0, no byte changed
  //REG: pos-arguments-swapped E decline.pas: no byte changed, no gate run
  //REG: inherited-without-ancestor A rules --json fixable=true
  //REG: inherited-without-ancestor B fires on before.pas
  //REG: inherited-without-ancestor C exit 0
  //REG: inherited-without-ancestor C unit byte-identical to after.pas
  //REG: inherited-without-ancestor D rule silent on the fixed unit
  //REG: inherited-without-ancestor D second --fix: exit 0, no byte changed
  //REG: inherited-without-ancestor E decline.pas: no byte changed, no gate run
  //REG: redundant-field-init A rules --json fixable=true
  //REG: redundant-field-init B fires on before.pas
  //REG: redundant-field-init C exit 0
  //REG: redundant-field-init C unit byte-identical to after.pas
  //REG: redundant-field-init D rule silent on the fixed unit
  //REG: redundant-field-init D second --fix: exit 0, no byte changed
  //REG: redundant-field-init E decline.pas: no byte changed, no gate run
  //REG: pos-arguments-swapped G refuse.pas fires
  //REG: pos-arguments-swapped G positive control: --no-compile-gate writes the breaking fix
  //REGISTRY-BEGIN
  TC4Registry.Add('T1AutofixACheck', [
    'missing-begin-end A rules --json fixable=true', 'missing-begin-end B fires on before.pas', 'missing-begin-end C exit 0',
    'missing-begin-end C unit byte-identical to after.pas', 'missing-begin-end D rule silent on the fixed unit',
    'missing-begin-end D second --fix: exit 0, no byte changed', 'missing-begin-end E decline.pas: no byte changed, no gate run',
    'redundant-begin-end A rules --json fixable=true', 'redundant-begin-end B fires on before.pas', 'redundant-begin-end C exit 0',
    'redundant-begin-end C unit byte-identical to after.pas', 'redundant-begin-end D rule silent on the fixed unit',
    'redundant-begin-end D second --fix: exit 0, no byte changed', 'redundant-begin-end E decline.pas: no byte changed, no gate run',
    'pos-arguments-swapped A rules --json fixable=true', 'pos-arguments-swapped B fires on before.pas', 'pos-arguments-swapped C exit 0',
    'pos-arguments-swapped C unit byte-identical to after.pas', 'pos-arguments-swapped D rule silent on the fixed unit',
    'pos-arguments-swapped D second --fix: exit 0, no byte changed', 'pos-arguments-swapped E decline.pas: no byte changed, no gate run',
    'inherited-without-ancestor A rules --json fixable=true', 'inherited-without-ancestor B fires on before.pas', 'inherited-without-ancestor C exit 0',
    'inherited-without-ancestor C unit byte-identical to after.pas', 'inherited-without-ancestor D rule silent on the fixed unit',
    'inherited-without-ancestor D second --fix: exit 0, no byte changed', 'inherited-without-ancestor E decline.pas: no byte changed, no gate run',
    'redundant-field-init A rules --json fixable=true', 'redundant-field-init B fires on before.pas', 'redundant-field-init C exit 0',
    'redundant-field-init C unit byte-identical to after.pas', 'redundant-field-init D rule silent on the fixed unit',
    'redundant-field-init D second --fix: exit 0, no byte changed', 'redundant-field-init E decline.pas: no byte changed, no gate run',
    'pos-arguments-swapped G refuse.pas fires', 'pos-arguments-swapped G positive control: --no-compile-gate writes the breaking fix']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT3s5AutofixATest);

end.
