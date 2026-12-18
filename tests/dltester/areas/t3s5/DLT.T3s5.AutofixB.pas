unit DLT.T3s5.AutofixB;

/// <summary>Twin of run_v166_AUTOFIX_B.ps1 (lane AUTOFIX-B, 1.66): `lint --fix` for unneeded-forward-declaration, missing-inherited-call, missing-begin-update, trivial-accessor, loop-off-by-one, stream-position-not-reset (the last four are manual-only suggestions) and the coded pos-arguments-swapped fixer (declines unless the call has exactly 2 arguments): the catalog rows, the rule fires, a plain --fix of a manual-only rule changes no byte, the named fix writes the unit byte-identical to after.pas, the rule is silent on it, a second fix changes no byte, decline.pas still fires and changes no byte and runs no gate.</summary>
/// <remarks>Full parity with run_v166_AUTOFIX_B.ps1 (1.70 TESTCONVCE): every Check of the runner is one test, the compile-gate arms included (C proof line / no proof line left, F gate refuses, G compile-error refusal; the fixes run through the gate with dcc like the runner, the --no-compile-gate calls are the runner's own positive controls). Every engine call is a SPAWNED hermetic engine on an AfDemo scratch copy (DLT.T3s5.Common TAf). Needs rsvars.bat as the runner. Category t3s5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_AUTOFIX_B.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s5')]
  TDLT3s5AutofixBTest = class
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
    procedure T1AutofixBCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T3s5.Common;

type
  /// <summary>One rule of the runner's table: its id and whether its fixer is a manual-only suggestion.</summary>
  TRuleSpec = record
    Id: string;
    Manual: Boolean;
  end;

const
  Specs: array[0..5] of TRuleSpec = (
    (Id: 'unneeded-forward-declaration'; Manual: False),
    (Id: 'missing-inherited-call'; Manual: False),
    (Id: 'missing-begin-update'; Manual: True),
    (Id: 'trivial-accessor'; Manual: True),
    (Id: 'loop-off-by-one'; Manual: True),
    (Id: 'stream-position-not-reset'; Manual: True));

procedure TDLT3s5AutofixBTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s5autofixb');
  try
    var Seq: Integer:= 0;
    for var Spec: TRuleSpec in Specs do
      TAf.RuleArms(Fx, FRec, Seq, TAf.Spec(Spec.Id, Spec.Manual, True));
    var Rule: string;
    // trivial-accessor: G (the compile-error refusal needs the gate; fires + the ungated positive control do not)
    Rule:= 'trivial-accessor';
    var G: TAfCopy:= TAf.NewCopy(Fx, Seq, Rule, 'refuse');
    FRec.Add(Rule + ' G refuse.pas fires', TAf.Found(Fx, G, Rule) = 1);
    TAf.RefuseArms(Fx, FRec, G, Rule);
    var Rg: TDLProcResult:= TAf.Fix(Fx, G, Rule, G.Proj, ['--no-compile-gate']);
    FRec.Add(Rule + ' G positive control: --no-compile-gate writes the breaking fix', C4Rx(TT3s5.ReadText(G.UnitPath), 'read FValue'), 'exit ' + IntToStr(Rg.ExitCode) + ' ' + Rg.Both);
    // loop-off-by-one: K a 1-based string is declined (REVFIX-166)
    Rule:= 'loop-off-by-one';
    var K: TAfCopy:= TAf.NewCopy(Fx, Seq, Rule, 'decline-string');
    FRec.Add(Rule + ' K decline-string.pas fires (Length(pS) downto 0 on a string)', TAf.Found(Fx, K, Rule) >= 1);
    var HK: TBytes:= TFile.ReadAllBytes(K.UnitPath);
    var Rk: TDLProcResult:= TAf.Fix(Fx, K, Rule, K.Proj, []);
    FRec.Add(Rule + ' K string: no byte changed, no gate run (no Length(pS) - 1)', TAf.BytesEq(HK, TFile.ReadAllBytes(K.UnitPath)) and (not Rk.Both.Contains('compile gate: build 1')),
      'exit ' + IntToStr(Rk.ExitCode) + ' ' + Rk.Both);
    // pos-arguments-swapped: coded fixer, exactly 2 arguments
    Rule:= 'pos-arguments-swapped';
    var H: TAfCopy:= TAf.NewCopy(Fx, Seq, Rule, 'decline3');
    FRec.Add(Rule + ' H decline3.pas fires (PosEx(pText, '';'', 2) has 3 arguments)', TAf.Found(Fx, H, Rule) >= 1);
    var HH: TBytes:= TFile.ReadAllBytes(H.UnitPath);
    var Rh: TDLProcResult:= TAf.Fix(Fx, H, Rule, H.Proj, []);
    FRec.Add(Rule + ' H 3-argument call: no byte changed, no gate run', TAf.BytesEq(HH, TFile.ReadAllBytes(H.UnitPath)) and (not Rh.Both.Contains('compile gate: build 1')),
      'exit ' + IntToStr(Rh.ExitCode) + ' ' + Rh.Both);
    FRec.Add(Rule + ' I the offset survives: PosEx(pText, '';'', 2) still in the unit', C4Rx(TT3s5.ReadText(H.UnitPath), 'PosEx\(pText, '';'', 2\)'));
    var P: TAfCopy:= TAf.NewCopy(Fx, Seq, Rule, 'before');
    var Rp: TDLProcResult:= TAf.Fix(Fx, P, Rule, P.Proj, []);
    FRec.Add(Rule + ' J 2-argument calls are still swapped (exit 0, Pos('';'', pText))', (Rp.ExitCode = 0) and C4Rx(TT3s5.ReadText(P.UnitPath), 'Pos\('';'', pText\)'),
      'exit ' + IntToStr(Rp.ExitCode) + ' ' + Rp.Both);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s5AutofixBTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s5AutofixBTest.T1AutofixBCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REG: unneeded-forward-declaration A rules --json fixable=true
  //REG: unneeded-forward-declaration B fires on before.pas
  //REG: unneeded-forward-declaration C exit 0
  //REG: unneeded-forward-declaration C proof line
  //REG: unneeded-forward-declaration C unit byte-identical to after.pas
  //REG: unneeded-forward-declaration C no proof line left
  //REG: unneeded-forward-declaration D rule silent on the fixed unit
  //REG: unneeded-forward-declaration D second --fix: exit 0, no byte changed
  //REG: unneeded-forward-declaration E decline.pas still fires (the decline is the fixer's, not a silent rule)
  //REG: unneeded-forward-declaration E decline.pas: no byte changed, no gate run
  //REG: unneeded-forward-declaration F gate refuses: exit 1, REFUSED (not-compiled)
  //REG: unneeded-forward-declaration F unit byte-identical after the refusal
  //REG: missing-inherited-call A rules --json fixable=true
  //REG: missing-inherited-call B fires on before.pas
  //REG: missing-inherited-call C exit 0
  //REG: missing-inherited-call C proof line
  //REG: missing-inherited-call C unit byte-identical to after.pas
  //REG: missing-inherited-call C no proof line left
  //REG: missing-inherited-call D rule silent on the fixed unit
  //REG: missing-inherited-call D second --fix: exit 0, no byte changed
  //REG: missing-inherited-call E decline.pas still fires (the decline is the fixer's, not a silent rule)
  //REG: missing-inherited-call E decline.pas: no byte changed, no gate run
  //REG: missing-inherited-call F gate refuses: exit 1, REFUSED (not-compiled)
  //REG: missing-inherited-call F unit byte-identical after the refusal
  //REG: missing-begin-update A rules --json fixable=true
  //REG: missing-begin-update A fix_manual_only=true
  //REG: missing-begin-update B fires on before.pas
  //REG: missing-begin-update M plain --fix (no --fix-rule) changes no byte
  //REG: missing-begin-update C exit 0
  //REG: missing-begin-update C proof line
  //REG: missing-begin-update C unit byte-identical to after.pas
  //REG: missing-begin-update C no proof line left
  //REG: missing-begin-update D rule silent on the fixed unit
  //REG: missing-begin-update D second --fix: exit 0, no byte changed
  //REG: missing-begin-update E decline.pas still fires (the decline is the fixer's, not a silent rule)
  //REG: missing-begin-update E decline.pas: no byte changed, no gate run
  //REG: missing-begin-update F gate refuses: exit 1, REFUSED (not-compiled)
  //REG: missing-begin-update F unit byte-identical after the refusal
  //REG: trivial-accessor A rules --json fixable=true
  //REG: trivial-accessor A fix_manual_only=true
  //REG: trivial-accessor B fires on before.pas
  //REG: trivial-accessor M plain --fix (no --fix-rule) changes no byte
  //REG: trivial-accessor C exit 0
  //REG: trivial-accessor C proof line
  //REG: trivial-accessor C unit byte-identical to after.pas
  //REG: trivial-accessor C no proof line left
  //REG: trivial-accessor D rule silent on the fixed unit
  //REG: trivial-accessor D second --fix: exit 0, no byte changed
  //REG: trivial-accessor E decline.pas still fires (the decline is the fixer's, not a silent rule)
  //REG: trivial-accessor E decline.pas: no byte changed, no gate run
  //REG: trivial-accessor F gate refuses: exit 1, REFUSED (not-compiled)
  //REG: trivial-accessor F unit byte-identical after the refusal
  //REG: loop-off-by-one A rules --json fixable=true
  //REG: loop-off-by-one A fix_manual_only=true
  //REG: loop-off-by-one B fires on before.pas
  //REG: loop-off-by-one M plain --fix (no --fix-rule) changes no byte
  //REG: loop-off-by-one C exit 0
  //REG: loop-off-by-one C proof line
  //REG: loop-off-by-one C unit byte-identical to after.pas
  //REG: loop-off-by-one C no proof line left
  //REG: loop-off-by-one D rule silent on the fixed unit
  //REG: loop-off-by-one D second --fix: exit 0, no byte changed
  //REG: loop-off-by-one E decline.pas still fires (the decline is the fixer's, not a silent rule)
  //REG: loop-off-by-one E decline.pas: no byte changed, no gate run
  //REG: loop-off-by-one F gate refuses: exit 1, REFUSED (not-compiled)
  //REG: loop-off-by-one F unit byte-identical after the refusal
  //REG: stream-position-not-reset A rules --json fixable=true
  //REG: stream-position-not-reset A fix_manual_only=true
  //REG: stream-position-not-reset B fires on before.pas
  //REG: stream-position-not-reset M plain --fix (no --fix-rule) changes no byte
  //REG: stream-position-not-reset C exit 0
  //REG: stream-position-not-reset C proof line
  //REG: stream-position-not-reset C unit byte-identical to after.pas
  //REG: stream-position-not-reset C no proof line left
  //REG: stream-position-not-reset D rule silent on the fixed unit
  //REG: stream-position-not-reset D second --fix: exit 0, no byte changed
  //REG: stream-position-not-reset E decline.pas still fires (the decline is the fixer's, not a silent rule)
  //REG: stream-position-not-reset E decline.pas: no byte changed, no gate run
  //REG: stream-position-not-reset F gate refuses: exit 1, REFUSED (not-compiled)
  //REG: stream-position-not-reset F unit byte-identical after the refusal
  //REG: trivial-accessor G refuse.pas fires
  //REG: trivial-accessor G gate refuses: exit 1, REFUSED (compile-error)
  //REG: trivial-accessor G unit byte-identical after the refusal
  //REG: trivial-accessor G positive control: --no-compile-gate writes the breaking fix
  //REG: loop-off-by-one K decline-string.pas fires (Length(pS) downto 0 on a string)
  //REG: loop-off-by-one K string: no byte changed, no gate run (no Length(pS) - 1)
  //REG: pos-arguments-swapped H decline3.pas fires (PosEx(pText, ';', 2) has 3 arguments)
  //REG: pos-arguments-swapped H 3-argument call: no byte changed, no gate run
  //REG: pos-arguments-swapped I the offset survives: PosEx(pText, ';', 2) still in the unit
  //REG: pos-arguments-swapped J 2-argument calls are still swapped (exit 0, Pos(';', pText))
  //REGISTRY-BEGIN
  TC4Registry.Add('T1AutofixBCheck', [
    'unneeded-forward-declaration A rules --json fixable=true', 'unneeded-forward-declaration B fires on before.pas',
    'unneeded-forward-declaration C exit 0', 'unneeded-forward-declaration C proof line',
    'unneeded-forward-declaration C unit byte-identical to after.pas', 'unneeded-forward-declaration C no proof line left',
    'unneeded-forward-declaration D rule silent on the fixed unit', 'unneeded-forward-declaration D second --fix: exit 0, no byte changed',
    'unneeded-forward-declaration E decline.pas still fires (the decline is the fixer''s, not a silent rule)',
    'unneeded-forward-declaration E decline.pas: no byte changed, no gate run',
    'unneeded-forward-declaration F gate refuses: exit 1, REFUSED (not-compiled)',
    'unneeded-forward-declaration F unit byte-identical after the refusal', 'missing-inherited-call A rules --json fixable=true',
    'missing-inherited-call B fires on before.pas', 'missing-inherited-call C exit 0', 'missing-inherited-call C proof line',
    'missing-inherited-call C unit byte-identical to after.pas', 'missing-inherited-call C no proof line left',
    'missing-inherited-call D rule silent on the fixed unit', 'missing-inherited-call D second --fix: exit 0, no byte changed',
    'missing-inherited-call E decline.pas still fires (the decline is the fixer''s, not a silent rule)',
    'missing-inherited-call E decline.pas: no byte changed, no gate run', 'missing-inherited-call F gate refuses: exit 1, REFUSED (not-compiled)',
    'missing-inherited-call F unit byte-identical after the refusal', 'missing-begin-update A rules --json fixable=true',
    'missing-begin-update A fix_manual_only=true', 'missing-begin-update B fires on before.pas',
    'missing-begin-update M plain --fix (no --fix-rule) changes no byte', 'missing-begin-update C exit 0', 'missing-begin-update C proof line',
    'missing-begin-update C unit byte-identical to after.pas', 'missing-begin-update C no proof line left',
    'missing-begin-update D rule silent on the fixed unit', 'missing-begin-update D second --fix: exit 0, no byte changed',
    'missing-begin-update E decline.pas still fires (the decline is the fixer''s, not a silent rule)',
    'missing-begin-update E decline.pas: no byte changed, no gate run', 'missing-begin-update F gate refuses: exit 1, REFUSED (not-compiled)',
    'missing-begin-update F unit byte-identical after the refusal', 'trivial-accessor A rules --json fixable=true',
    'trivial-accessor A fix_manual_only=true', 'trivial-accessor B fires on before.pas',
    'trivial-accessor M plain --fix (no --fix-rule) changes no byte', 'trivial-accessor C exit 0', 'trivial-accessor C proof line',
    'trivial-accessor C unit byte-identical to after.pas', 'trivial-accessor C no proof line left',
    'trivial-accessor D rule silent on the fixed unit', 'trivial-accessor D second --fix: exit 0, no byte changed',
    'trivial-accessor E decline.pas still fires (the decline is the fixer''s, not a silent rule)',
    'trivial-accessor E decline.pas: no byte changed, no gate run', 'trivial-accessor F gate refuses: exit 1, REFUSED (not-compiled)',
    'trivial-accessor F unit byte-identical after the refusal', 'loop-off-by-one A rules --json fixable=true',
    'loop-off-by-one A fix_manual_only=true', 'loop-off-by-one B fires on before.pas',
    'loop-off-by-one M plain --fix (no --fix-rule) changes no byte', 'loop-off-by-one C exit 0', 'loop-off-by-one C proof line',
    'loop-off-by-one C unit byte-identical to after.pas', 'loop-off-by-one C no proof line left', 'loop-off-by-one D rule silent on the fixed unit',
    'loop-off-by-one D second --fix: exit 0, no byte changed',
    'loop-off-by-one E decline.pas still fires (the decline is the fixer''s, not a silent rule)',
    'loop-off-by-one E decline.pas: no byte changed, no gate run', 'loop-off-by-one F gate refuses: exit 1, REFUSED (not-compiled)',
    'loop-off-by-one F unit byte-identical after the refusal', 'stream-position-not-reset A rules --json fixable=true',
    'stream-position-not-reset A fix_manual_only=true', 'stream-position-not-reset B fires on before.pas',
    'stream-position-not-reset M plain --fix (no --fix-rule) changes no byte', 'stream-position-not-reset C exit 0',
    'stream-position-not-reset C proof line', 'stream-position-not-reset C unit byte-identical to after.pas',
    'stream-position-not-reset C no proof line left', 'stream-position-not-reset D rule silent on the fixed unit',
    'stream-position-not-reset D second --fix: exit 0, no byte changed',
    'stream-position-not-reset E decline.pas still fires (the decline is the fixer''s, not a silent rule)',
    'stream-position-not-reset E decline.pas: no byte changed, no gate run',
    'stream-position-not-reset F gate refuses: exit 1, REFUSED (not-compiled)', 'stream-position-not-reset F unit byte-identical after the refusal',
    'trivial-accessor G refuse.pas fires', 'trivial-accessor G gate refuses: exit 1, REFUSED (compile-error)',
    'trivial-accessor G unit byte-identical after the refusal', 'trivial-accessor G positive control: --no-compile-gate writes the breaking fix',
    'loop-off-by-one K decline-string.pas fires (Length(pS) downto 0 on a string)',
    'loop-off-by-one K string: no byte changed, no gate run (no Length(pS) - 1)',
    'pos-arguments-swapped H decline3.pas fires (PosEx(pText, '';'', 2) has 3 arguments)',
    'pos-arguments-swapped H 3-argument call: no byte changed, no gate run',
    'pos-arguments-swapped I the offset survives: PosEx(pText, '';'', 2) still in the unit',
    'pos-arguments-swapped J 2-argument calls are still swapped (exit 0, Pos('';'', pText))']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT3s5AutofixBTest);

end.
