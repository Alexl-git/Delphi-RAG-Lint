unit DLT.V210tailsd.CycleVerifyCopies;

/// <summary>2.1 TAILS21D (N39 #1/#2): `cycles --fix` verification compares the predicted and the re-indexed
/// `cycles` output beside the conditional library copies -- a group made only of copies is a library's cycle
/// that no project fix can make or break, so it neither verifies nor fails a fix.</summary>
/// <remarks>White-box over DRagLint.CLI.CycleFix.SameCyclesOutputBesideCopies (pure). The controls prove a
/// group holding one project unit, or a copy group the list does not name, still makes the outputs differ.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Copy-only groups are dropped from both sides; every other group still counts.</summary>
  [TestFixture]
  [Category('v210tailsd')]
  TDLV210CycleVerifyCopiesTest = class
  public
    /// <summary>No predicted cycle; the re-index added two copy-only groups: verified.</summary>
    [Test] procedure B1_CopyOnlyGroupsAddedByTheReindexVerify;
    /// <summary>A predicted project group plus an added copy-only group: verified, and the project group
    /// still has to match.</summary>
    [Test] procedure B2_ProjectGroupStillCompared;
    /// <summary>Control: a copy group whose units the list does not all name still differs.</summary>
    [Test] procedure C1_UnnamedCopyGroupStillDiffers;
    /// <summary>Control: a group with one project unit beside copies still differs.</summary>
    [Test] procedure C2_MixedGroupStillDiffers;
    /// <summary>Unit names match in any case.</summary>
    [Test] procedure B3_CaseInsensitive;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.Report.CyclePlan,
  DRagLint.CLI.CycleFix;

function Group(const pUnits: array of string): string;
begin
  var U: TArray<string>:= nil;
  for var S: string in pUnits do U:= U + [S];
  Result:= Format(CCycleGroupFmt, [Length(U), string.Join(' <-> ', U), CCycleTagImplOnly]);
end;

function Report(const pGroups: array of string): string;
begin
  if Length(pGroups) = 0 then Exit(CCycleNone);
  Result:= Format(CCycleCountFmt, [Length(pGroups)]);
  for var G: string in pGroups do Result:= Result + #10 + G;
  Result:= Result + #10 + CCycleEdgesHint;
end;

procedure TDLV210CycleVerifyCopiesTest.B1_CopyOnlyGroupsAddedByTheReindexVerify;
begin
  var Actual: string:= Report([Group(['IdTCP', 'IdStack']), Group(['dxCore', 'dxBase'])]);
  Assert.IsFalse(SameCyclesOutput(Report([]), Actual), 'control: the plain comparison differs');
  Assert.IsTrue(SameCyclesOutputBesideCopies(Report([]), Actual, ['IdTCP', 'IdStack', 'dxCore', 'dxBase']));
end;

procedure TDLV210CycleVerifyCopiesTest.B2_ProjectGroupStillCompared;
begin
  var Predicted: string:= Report([Group(['PA', 'PB'])]);
  var Actual   : string:= Report([Group(['PB', 'PA']), Group(['IdTCP', 'IdStack'])]);
  Assert.IsTrue(SameCyclesOutputBesideCopies(Predicted, Actual, ['IdTCP', 'IdStack']));
  Assert.IsFalse(SameCyclesOutputBesideCopies(Predicted, Report([Group(['PA', 'PC']), Group(['IdTCP', 'IdStack'])]),
    ['IdTCP', 'IdStack']), 'the project group must still match');
end;

procedure TDLV210CycleVerifyCopiesTest.C1_UnnamedCopyGroupStillDiffers;
begin
  Assert.IsFalse(SameCyclesOutputBesideCopies(Report([]), Report([Group(['IdTCP', 'IdStack'])]), ['IdTCP']));
end;

procedure TDLV210CycleVerifyCopiesTest.C2_MixedGroupStillDiffers;
begin
  Assert.IsFalse(SameCyclesOutputBesideCopies(Report([]), Report([Group(['PA', 'IdTCP'])]), ['IdTCP']));
end;

procedure TDLV210CycleVerifyCopiesTest.B3_CaseInsensitive;
begin
  Assert.IsTrue(SameCyclesOutputBesideCopies(Report([]), Report([Group(['IdTCP', 'IdStack'])]), ['idtcp', 'IDSTACK']));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210CycleVerifyCopiesTest);

end.
