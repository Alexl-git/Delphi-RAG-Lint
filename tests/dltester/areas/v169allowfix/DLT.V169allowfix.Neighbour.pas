unit DLT.V169allowfix.Neighbour;

/// <summary>`allow --fix-line N --fix-rule R --apply` rewrites the marker of the finding on line N only. A marker
/// of the same rule on a NEIGHBOURING line of the same uses clause (a different unit, a different finding) must
/// stay byte for byte; a marker that really is the superseded one of a wrapped statement must still go.</summary>
/// <remarks>Defect: INBOX-allow-fixline-deletes-neighbour-marker. FindSupersededMarker walked every line up to
/// the next `;` and took any same-rule marker whose hash did not match its own line (a manifest `@0001` hash, a
/// stale hash), so in `uses A, B, C;` allowing A deleted B's marker. Category v169allowfix.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>allow --apply and the neighbouring marker.</summary>
  [TestFixture]
  [Category('v169allowfix')]
  TDLTV169AllowFixNeighbourTest = class
  strict private
    FWork: string;
    FUses: string;
    FWrap: string;
    FUsesBefore: TArray<string>;
    FUsesAfter: TArray<string>;
    FWrapBefore: TArray<string>;
    FWrapAfter: TArray<string>;
    FUsesExit: Integer;
    FWrapExit: Integer;
  public
    /// <summary>Writes both fixtures, runs the two allows.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>precondition: both allows exit 0.</summary>
    [Test] procedure AllowsExitZero;
    /// <summary>POSITIVE CONTROL: the anchor line of the uses clause gets a fresh marker with a real hash.</summary>
    [Test] procedure UsesAnchorGetsMarker;
    /// <summary>the marker on the line BELOW the anchor stays byte for byte.</summary>
    [Test] procedure UsesMarkerBelowUntouched;
    /// <summary>the marker on the last (`;`) line stays byte for byte.</summary>
    [Test] procedure UsesMarkerOnTerminatorUntouched;
    /// <summary>the marker on the line ABOVE the anchor stays byte for byte.</summary>
    [Test] procedure UsesMarkerAboveUntouched;
    /// <summary>re-allowing the line that already carries a marker leaves one marker on it (same line).</summary>
    [Test] procedure SameLineReplacedOnce;
    /// <summary>POSITIVE CONTROL: the superseded marker of a wrapped statement is still removed.</summary>
    [Test] procedure WrappedSupersededStillRemoved;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.WorkDir,
  DLT.T2a1;

const
  UNIT_USES = '''
unit uU;
interface
uses
  System.Types,  // @OK@ unused-unit-in-uses@0001 -- REVIEWED x: above
  System.SysUtils,
  System.Classes,  // @OK@ unused-unit-in-uses@0001 -- REVIEWED x: below
  System.Math;  // @OK@ unused-unit-in-uses@0001 -- REVIEWED x: terminator
implementation
end.
''';

  UNIT_WRAP = '''
unit uW;
interface
implementation
procedure Build(const AItems: array of string; out AOut: string);
var
  I  : Integer;
  Str: string ;
begin
  Str := '';
  for I := Low(AItems) to High(AItems) do
    Str := Str + Format(
      ' [%d] item: %s', [I, AItems[I]]); // @OK@ concat-in-loop@54b7
  AOut := Str;
end;
end.
''';

  RULE_USES = 'unused-unit-in-uses';

procedure TDLTV169AllowFixNeighbourTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v169allowfix');
  FUses:= TPath.Combine(FWork, 'uU.pas');
  FWrap:= TPath.Combine(FWork, 'uW.pas');
  TT2a1.Put(FUses, UNIT_USES.Replace('@OK@', 'dl:ok'));
  TT2a1.Put(FWrap, UNIT_WRAP.Replace('@OK@', 'dl:ok'));
  FUsesBefore:= TT2a1.GetLines(FUses);
  FWrapBefore:= TT2a1.GetLines(FWrap);
  // Step 1: the anchor is System.SysUtils (no marker yet; the finding is on that line).
  FUsesExit:= TDLEngine.Run(['allow', FUses, '--fix-line', IntToStr(TT2a1.LineOf(FUsesBefore, 'System.SysUtils,')),
    '--fix-rule', RULE_USES, '--apply'], FWork).ExitCode;
  // Step 2: allow the SAME line again (same-line marker replaced, never doubled).
  TDLEngine.Run(['allow', FUses, '--fix-line', IntToStr(TT2a1.LineOf(FUsesBefore, 'System.SysUtils,')),
    '--fix-rule', RULE_USES, '--apply'], FWork);
  FUsesAfter:= TT2a1.GetLines(FUses);
  FWrapExit:= TDLEngine.Run(['allow', FWrap, '--fix-line', IntToStr(TT2a1.LineOf(FWrapBefore, 'Str := Str + Format(')),
    '--fix-rule', 'concat-in-loop', '--apply'], FWork).ExitCode;
  FWrapAfter:= TT2a1.GetLines(FWrap);
end;

procedure TDLTV169AllowFixNeighbourTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV169AllowFixNeighbourTest.AllowsExitZero;
begin
  Assert.IsTrue((FUsesExit = 0) and (FWrapExit = 0), Format('allow exits: uses=%d wrap=%d', [FUsesExit, FWrapExit]));
end;

procedure TDLTV169AllowFixNeighbourTest.UsesAnchorGetsMarker;
begin
  var L: Integer:= TT2a1.LineOf(FUsesAfter, 'System.SysUtils,');
  Assert.IsTrue(FUsesAfter[L - 1].Contains('dl:ok ' + RULE_USES + '@') and not FUsesAfter[L - 1].Contains('@0001'),
    'anchor line must carry a fresh marker: ' + FUsesAfter[L - 1]);
end;

procedure TDLTV169AllowFixNeighbourTest.UsesMarkerBelowUntouched;
begin
  var L: Integer:= TT2a1.LineOf(FUsesBefore, 'System.Classes,');
  Assert.AreEqual(FUsesBefore[L - 1], FUsesAfter[L - 1], 'marker below the anchor must stay byte for byte');
end;

procedure TDLTV169AllowFixNeighbourTest.UsesMarkerOnTerminatorUntouched;
begin
  var L: Integer:= TT2a1.LineOf(FUsesBefore, 'System.Math;');
  Assert.AreEqual(FUsesBefore[L - 1], FUsesAfter[L - 1], 'marker on the terminator line must stay byte for byte');
end;

procedure TDLTV169AllowFixNeighbourTest.UsesMarkerAboveUntouched;
begin
  var L: Integer:= TT2a1.LineOf(FUsesBefore, 'System.Types,');
  Assert.AreEqual(FUsesBefore[L - 1], FUsesAfter[L - 1], 'marker above the anchor must stay byte for byte');
end;

procedure TDLTV169AllowFixNeighbourTest.SameLineReplacedOnce;
begin
  var L: Integer:= TT2a1.LineOf(FUsesAfter, 'System.SysUtils,');
  Assert.IsTrue(Length(FUsesAfter[L - 1].Split(['dl:ok '])) = 2, 'exactly one dl:ok on the re-allowed line: ' + FUsesAfter[L - 1]);
end;

procedure TDLTV169AllowFixNeighbourTest.WrappedSupersededStillRemoved;
begin
  var Anchor: Integer:= TT2a1.LineOf(FWrapAfter, 'Str := Str + Format(');
  var Cont: Integer:= TT2a1.LineOf(FWrapAfter, ' [%d] item: %s''');
  Assert.IsTrue(FWrapAfter[Anchor - 1].Contains('dl:ok concat-in-loop@') and not FWrapAfter[Cont - 1].Contains('dl:ok'),
    'wrapped statement: marker moved to the anchor, continuation marker removed: ' + FWrapAfter[Anchor - 1] + ' | ' + FWrapAfter[Cont - 1]);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV169AllowFixNeighbourTest);

end.
