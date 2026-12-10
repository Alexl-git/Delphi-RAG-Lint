unit DLT.T4as4.UsedBeforeAssignmentShadowSlots;

/// <summary>Twin of run_used_before_assignment_shadow_slots.ps1: an inner inferred var does not shadow the outer slot of the same name for used-before-assignment (outer managed local silent, outer unassigned Integer an error, inner no-initialiser var an error, sibling block with initialiser silent, a genuine may-path says MAY).</summary>
/// <remarks>Same 7 checks as the runner: one spawned text-mode `lint &lt;file&gt; --rules-dir`, findings read by source line. Category t4as4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_used_before_assignment_shadow_slots.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as4')]
  TDLT4as4UsedBeforeAssignmentShadowSlotsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T4ShadowSlotCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4as1.Common,
  DLT.T4as3.Common,
  DLT.T4as4.Common,
  DLT.T4as4.Fixtures;

procedure TDLT4as4UsedBeforeAssignmentShadowSlotsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as4shadow');
  try
    Fx.Put('uUbaShadow.pas', TT44Fix.UsedBeforeAssignmentShadowSlots1);
    var Out: string:= TT4.Go(Fx, ['lint', Fx.P('uUbaShadow.pas'), '--rules-dir', TT43.Rules]).Both;
    var L11: TArray<string>:= TT44.RuleAt(Out, 'used-before-assignment:', 11);
    var L23: TArray<string>:= TT44.RuleAt(Out, 'used-before-assignment:', 23);  // dl:ok large-magic-number@3e9c -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    var L35: TArray<string>:= TT44.RuleAt(Out, 'used-before-assignment:', 35);  // dl:ok large-magic-number@8e2b -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    var L44: TArray<string>:= TT44.RuleAt(Out, 'used-before-assignment:', 44);  // dl:ok large-magic-number@ab01 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    var L49: TArray<string>:= TT44.RuleAt(Out, 'used-before-assignment:', 49);  // dl:ok large-magic-number@4b9d -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    var L58: TArray<string>:= TT44.RuleAt(Out, 'used-before-assignment:', 58);  // dl:ok large-magic-number@ff5e -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('M1 control: plain managed local silent', Length(L11) = 0, TT44.Bar(L11));
    FRec.Add('M2: outer string after inner inferred var not reported', Length(L23) = 0, TT44.Bar(L23));
    FRec.Add('M3: outer never-assigned Integer is reported', Length(L35) = 1, TT44.Bar(L35));
    FRec.Add('M3: ... as IS used (error), not MAY', TT44.Bar(L35).Contains('is used before'), TT44.Bar(L35));
    FRec.Add('M4 control: inner varDef with no assignment is an error', TT44.Bar(L44).Contains('is used before'), TT44.Bar(L44));
    FRec.Add('M4: sibling-block declaration with initialiser silent', Length(L49) = 0, TT44.Bar(L49));
    FRec.Add('M5 control: genuine may-path still says MAY', TT44.Bar(L58).Contains('may be used before'), TT44.Bar(L58));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as4UsedBeforeAssignmentShadowSlotsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as4UsedBeforeAssignmentShadowSlotsTest.T4ShadowSlotCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4ShadowSlotCheck', ['M1 control: plain managed local silent', 'M2: outer string after inner inferred var not reported', 'M3: outer never-assigned Integer is reported',
    'M3: ... as IS used (error), not MAY', 'M4 control: inner varDef with no assignment is an error', 'M4: sibling-block declaration with initialiser silent',
    'M5 control: genuine may-path still says MAY']);
  TDUnitX.RegisterTestFixture(TDLT4as4UsedBeforeAssignmentShadowSlotsTest);

end.
