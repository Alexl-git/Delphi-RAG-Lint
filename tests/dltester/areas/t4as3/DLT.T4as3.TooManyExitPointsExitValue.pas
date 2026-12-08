unit DLT.T4as3.TooManyExitPointsExitValue;

/// <summary>Twin of run_too_many_exit_points_exit_value.ps1: too-many-exit-points counts `Exit(V)` once (three valued exits stay under the threshold of 5, six count 6 not 12), still counts bare `exit;` and mixed forms, and does not fold a nested routine's exits into its parent.</summary>
/// <remarks>Same 7 checks as the runner; one spawned text-mode `lint &lt;file&gt; --rules-dir &lt;repo rules&gt;`. The finding is mapped to its routine by the header line it anchors on. Category t4as3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_too_many_exit_points_exit_value.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as3')]
  TDLT4as3TooManyExitPointsExitValueTest = class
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
    procedure T1ExitValueCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.T4as1.Common,
  DLT.T4as3.Common;

function FixtureLines: TArray<string>;
begin
  Result:= ['unit uExits;', '', 'interface', '', 'function ThreeValued(A: Integer): Boolean;', 'function SixValued(A: Integer): Boolean;', 'function SixBare(A: Integer): Boolean;',
    'function SixMixed(A: Integer): Boolean;', 'function OuterWithNested(A: Integer): Boolean;', '', 'implementation', '', 'function ThreeValued(A: Integer): Boolean;', 'begin',
    '  if A = 1 then Exit(False);', '  if A = 2 then Exit(False);', '  if A = 3 then Exit(False);', '  Result := True;', 'end;', '', 'function SixValued(A: Integer): Boolean;', 'begin',
    '  if A = 1 then Exit(True);', '  if A = 2 then Exit(True);', '  if A = 3 then Exit(True);', '  if A = 4 then Exit(True);', '  if A = 5 then Exit(True);',
    '  if A = 6 then Exit(True);', '  Result := False;', 'end;', '', 'function SixBare(A: Integer): Boolean;', 'begin', '  Result := False;', '  if A = 1 then exit;',
    '  if A = 2 then exit;', '  if A = 3 then exit;', '  if A = 4 then exit;', '  if A = 5 then exit;', '  if A = 6 then exit;', '  Result := True;', 'end;', '',
    'function SixMixed(A: Integer): Boolean;', 'begin', '  Result := False;', '  if A = 1 then exit;', '  if A = 2 then exit;', '  if A = 3 then exit;', '  if A = 4 then Exit(True);',
    '  if A = 5 then Exit(True);', '  if A = 6 then Exit(True);', '  Result := True;', 'end;', '', 'function OuterWithNested(A: Integer): Boolean;', '',
    '  function Inner(B: Integer): Boolean;', '  begin', '    if B = 1 then Exit(False);', '    if B = 2 then Exit(False);', '    if B = 3 then Exit(False);',
    '    if B = 4 then Exit(False);', '    if B = 5 then Exit(False);', '    if B = 6 then Exit(False);', '    Result := True;', '  end;', '', 'begin', '  if A = 1 then Exit(False);',
    '  if A = 2 then Exit(False);', '  Result := Inner(A);', 'end;', '', 'end.'];
end;

function CountFor(const pOut: string; const pSrc: TArray<string>; const pRoutine: string): Integer;
begin
  Result:= 0;
  for var L: string in pOut.Split([#10]) do
  begin
    if not L.Contains('too-many-exit-points') then
      Continue;
    var M: TMatch:= TRegEx.Match(L, ':(\d+):\d+\s');
    if M.Success and (StrToInt(M.Groups[1].Value) <= Length(pSrc)) and TRegEx.IsMatch(pSrc[StrToInt(M.Groups[1].Value) - 1], TRegEx.Escape(pRoutine), [roIgnoreCase]) then
    begin
      var N: TMatch:= TRegEx.Match(L, 'has (\d+) Exit statements');
      if N.Success then
        Exit(StrToInt(N.Groups[1].Value));
    end;
  end;
end;

procedure TDLT4as3TooManyExitPointsExitValueTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as3tmep');
  try
    var Src: TArray<string>:= FixtureLines;
    Fx.Put('uExits.pas', TT4.Ln(Src));
    var Out: string:= TT43.LintText(Fx, [Fx.P('uExits.pas'), '--rules-dir', TT43.Rules]);
    FRec.Add('K1 three `Exit(V)` is BELOW the threshold and is NOT reported', CountFor(Out, Src, 'ThreeValued') = 0, 'reported count: ' + IntToStr(CountFor(Out, Src, 'ThreeValued')));
    FRec.Add('K2 six `Exit(V)` counts 6, not 12', CountFor(Out, Src, 'SixValued') = 6, 'reported count: ' + IntToStr(CountFor(Out, Src, 'SixValued')));  // dl:ok magic-literal@7cb9 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('K3 CONTROL six bare `exit;` still counts 6', CountFor(Out, Src, 'SixBare') = 6, 'reported count: ' + IntToStr(CountFor(Out, Src, 'SixBare')));  // dl:ok magic-literal@fd07 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('K4 CONTROL mixed 3 bare + 3 valued counts 6', CountFor(Out, Src, 'SixMixed') = 6, 'reported count: ' + IntToStr(CountFor(Out, Src, 'SixMixed')));  // dl:ok magic-literal@d9d3 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('K5 CONTROL a nested routine`s exits are NOT counted into its parent', CountFor(Out, Src, 'function OuterWithNested') = 0,
      'outer reported: ' + IntToStr(CountFor(Out, Src, 'function OuterWithNested')));
    FRec.Add('K5 CONTROL the nested routine IS reported on its own, with 6', CountFor(Out, Src, 'function Inner') = 6, 'inner reported: ' + IntToStr(CountFor(Out, Src, 'function Inner')));  // dl:ok magic-literal@5f37 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('VACUITY the rule ran at all', TT43.Rx(Out, 'too-many-exit-points'), 'no too-many-exit-points findings whatsoever -- the rule may be disabled');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as3TooManyExitPointsExitValueTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as3TooManyExitPointsExitValueTest.T1ExitValueCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ExitValueCheck', ['K1 three `Exit(V)` is BELOW the threshold and is NOT reported', 'K2 six `Exit(V)` counts 6, not 12', 'K3 CONTROL six bare `exit;` still counts 6',
    'K4 CONTROL mixed 3 bare + 3 valued counts 6', 'K5 CONTROL a nested routine`s exits are NOT counted into its parent', 'K5 CONTROL the nested routine IS reported on its own, with 6',
    'VACUITY the rule ran at all']);
  TDUnitX.RegisterTestFixture(TDLT4as3TooManyExitPointsExitValueTest);

end.
