unit DLT.T3s5.AutofixA;

/// <summary>Twin of run_v166_AUTOFIX_A.ps1 (lane AUTOFIX-A, 1.66): `lint --fix` for missing-begin-end, redundant-begin-end, pos-arguments-swapped, inherited-without-ancestor and redundant-field-init: the catalog row (fixable), the rule fires on before.pas, the fix writes the unit byte-identical to after.pas, the rule is silent on it, a second fix changes no byte, decline.pas changes no byte and runs no gate; pos-arguments-swapped: refuse.pas fires and --no-compile-gate writes the breaking fix.</summary>
/// <remarks>Full parity with run_v166_AUTOFIX_A.ps1 (1.70 TESTCONVCE): every Check of the runner is one test, the compile-gate arms included (C proof line / no proof line left, F gate refuses, G compile-error refusal; the fixes run through the gate with dcc like the runner, the --no-compile-gate calls are the runner's own positive controls). Every engine call is a SPAWNED hermetic engine on an AfDemo scratch copy (DLT.T3s5.Common TAf). Needs rsvars.bat as the runner. Category t3s5.</remarks>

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
      TAf.RuleArms(Fx, FRec, Seq, TAf.Spec(Rule, False, False));
    // pos-arguments-swapped: G (the compile-error refusal needs the gate; fires + the ungated positive control do not)
    var Rule: string:= 'pos-arguments-swapped';
    var G: TAfCopy:= TAf.NewCopy(Fx, Seq, Rule, 'refuse');
    FRec.Add(Rule + ' G refuse.pas fires', TAf.Found(Fx, G, Rule) = 1);
    TAf.RefuseArms(Fx, FRec, G, Rule);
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
  //REG: missing-begin-end C proof line
  //REG: missing-begin-end C unit byte-identical to after.pas
  //REG: missing-begin-end C no proof line left
  //REG: missing-begin-end D rule silent on the fixed unit
  //REG: missing-begin-end D second --fix: exit 0, no byte changed
  //REG: missing-begin-end E decline.pas: no byte changed, no gate run
  //REG: missing-begin-end F gate refuses: exit 1, REFUSED (not-compiled)
  //REG: missing-begin-end F unit byte-identical after the refusal
  //REG: redundant-begin-end A rules --json fixable=true
  //REG: redundant-begin-end B fires on before.pas
  //REG: redundant-begin-end C exit 0
  //REG: redundant-begin-end C proof line
  //REG: redundant-begin-end C unit byte-identical to after.pas
  //REG: redundant-begin-end C no proof line left
  //REG: redundant-begin-end D rule silent on the fixed unit
  //REG: redundant-begin-end D second --fix: exit 0, no byte changed
  //REG: redundant-begin-end E decline.pas: no byte changed, no gate run
  //REG: redundant-begin-end F gate refuses: exit 1, REFUSED (not-compiled)
  //REG: redundant-begin-end F unit byte-identical after the refusal
  //REG: pos-arguments-swapped A rules --json fixable=true
  //REG: pos-arguments-swapped B fires on before.pas
  //REG: pos-arguments-swapped C exit 0
  //REG: pos-arguments-swapped C proof line
  //REG: pos-arguments-swapped C unit byte-identical to after.pas
  //REG: pos-arguments-swapped C no proof line left
  //REG: pos-arguments-swapped D rule silent on the fixed unit
  //REG: pos-arguments-swapped D second --fix: exit 0, no byte changed
  //REG: pos-arguments-swapped E decline.pas: no byte changed, no gate run
  //REG: pos-arguments-swapped F gate refuses: exit 1, REFUSED (not-compiled)
  //REG: pos-arguments-swapped F unit byte-identical after the refusal
  //REG: inherited-without-ancestor A rules --json fixable=true
  //REG: inherited-without-ancestor B fires on before.pas
  //REG: inherited-without-ancestor C exit 0
  //REG: inherited-without-ancestor C proof line
  //REG: inherited-without-ancestor C unit byte-identical to after.pas
  //REG: inherited-without-ancestor C no proof line left
  //REG: inherited-without-ancestor D rule silent on the fixed unit
  //REG: inherited-without-ancestor D second --fix: exit 0, no byte changed
  //REG: inherited-without-ancestor E decline.pas: no byte changed, no gate run
  //REG: inherited-without-ancestor F gate refuses: exit 1, REFUSED (not-compiled)
  //REG: inherited-without-ancestor F unit byte-identical after the refusal
  //REG: redundant-field-init A rules --json fixable=true
  //REG: redundant-field-init B fires on before.pas
  //REG: redundant-field-init C exit 0
  //REG: redundant-field-init C proof line
  //REG: redundant-field-init C unit byte-identical to after.pas
  //REG: redundant-field-init C no proof line left
  //REG: redundant-field-init D rule silent on the fixed unit
  //REG: redundant-field-init D second --fix: exit 0, no byte changed
  //REG: redundant-field-init E decline.pas: no byte changed, no gate run
  //REG: redundant-field-init F gate refuses: exit 1, REFUSED (not-compiled)
  //REG: redundant-field-init F unit byte-identical after the refusal
  //REG: pos-arguments-swapped G refuse.pas fires
  //REG: pos-arguments-swapped G gate refuses: exit 1, REFUSED (compile-error)
  //REG: pos-arguments-swapped G unit byte-identical after the refusal
  //REG: pos-arguments-swapped G positive control: --no-compile-gate writes the breaking fix
  //REGISTRY-BEGIN
  TC4Registry.Add('T1AutofixACheck', [
    'missing-begin-end A rules --json fixable=true', 'missing-begin-end B fires on before.pas', 'missing-begin-end C exit 0',
    'missing-begin-end C proof line', 'missing-begin-end C unit byte-identical to after.pas', 'missing-begin-end C no proof line left',
    'missing-begin-end D rule silent on the fixed unit', 'missing-begin-end D second --fix: exit 0, no byte changed',
    'missing-begin-end E decline.pas: no byte changed, no gate run', 'missing-begin-end F gate refuses: exit 1, REFUSED (not-compiled)',
    'missing-begin-end F unit byte-identical after the refusal', 'redundant-begin-end A rules --json fixable=true',
    'redundant-begin-end B fires on before.pas', 'redundant-begin-end C exit 0', 'redundant-begin-end C proof line',
    'redundant-begin-end C unit byte-identical to after.pas', 'redundant-begin-end C no proof line left',
    'redundant-begin-end D rule silent on the fixed unit', 'redundant-begin-end D second --fix: exit 0, no byte changed',
    'redundant-begin-end E decline.pas: no byte changed, no gate run', 'redundant-begin-end F gate refuses: exit 1, REFUSED (not-compiled)',
    'redundant-begin-end F unit byte-identical after the refusal', 'pos-arguments-swapped A rules --json fixable=true',
    'pos-arguments-swapped B fires on before.pas', 'pos-arguments-swapped C exit 0', 'pos-arguments-swapped C proof line',
    'pos-arguments-swapped C unit byte-identical to after.pas', 'pos-arguments-swapped C no proof line left',
    'pos-arguments-swapped D rule silent on the fixed unit', 'pos-arguments-swapped D second --fix: exit 0, no byte changed',
    'pos-arguments-swapped E decline.pas: no byte changed, no gate run', 'pos-arguments-swapped F gate refuses: exit 1, REFUSED (not-compiled)',
    'pos-arguments-swapped F unit byte-identical after the refusal', 'inherited-without-ancestor A rules --json fixable=true',
    'inherited-without-ancestor B fires on before.pas', 'inherited-without-ancestor C exit 0', 'inherited-without-ancestor C proof line',
    'inherited-without-ancestor C unit byte-identical to after.pas', 'inherited-without-ancestor C no proof line left',
    'inherited-without-ancestor D rule silent on the fixed unit', 'inherited-without-ancestor D second --fix: exit 0, no byte changed',
    'inherited-without-ancestor E decline.pas: no byte changed, no gate run',
    'inherited-without-ancestor F gate refuses: exit 1, REFUSED (not-compiled)', 'inherited-without-ancestor F unit byte-identical after the refusal',
    'redundant-field-init A rules --json fixable=true', 'redundant-field-init B fires on before.pas', 'redundant-field-init C exit 0',
    'redundant-field-init C proof line', 'redundant-field-init C unit byte-identical to after.pas', 'redundant-field-init C no proof line left',
    'redundant-field-init D rule silent on the fixed unit', 'redundant-field-init D second --fix: exit 0, no byte changed',
    'redundant-field-init E decline.pas: no byte changed, no gate run', 'redundant-field-init F gate refuses: exit 1, REFUSED (not-compiled)',
    'redundant-field-init F unit byte-identical after the refusal', 'pos-arguments-swapped G refuse.pas fires',
    'pos-arguments-swapped G gate refuses: exit 1, REFUSED (compile-error)', 'pos-arguments-swapped G unit byte-identical after the refusal',
    'pos-arguments-swapped G positive control: --no-compile-gate writes the breaking fix']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT3s5AutofixATest);

end.
