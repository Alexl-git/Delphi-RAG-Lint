unit DLT.T4fs16.FlowSamePredicateGuard;

/// <summary>Twin of run_flow_same_predicate_guard.ps1: a read guarded by the SAME bare predicate that guarded the assignment is not "used before assigned". One fixture unit (eight routines: SamePredicate, TrueUnassigned, FlagReassigned, NotPredicate, ElseArm, WitnessUnpaired, SamePredicateIfElse, SamePredicateAsgIfElse) linted with `lint &lt;file&gt;`; the three SILENT cases (suppression, plus the if..then..ELSE widening in both directions) and the five controls that must still FIRE (never assigned, predicate rewritten between the guards, `if not P`, the else arm, differing witness predicates).</summary>
/// <remarks>Twin of run_flow_same_predicate_guard.ps1, check for check (11 checks, one id per runner label). The runner's "node" blocker was a keyword match: the runner is a pure CLI lint run. The anchor lines are found by the runner's own regexes (case-insensitive, the second `if P then Sum := Sum + V;` for FlagReassigned); the engine is spawned on the fixture in the scratch folder. Category T4fs16.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_flow_same_predicate_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs16')]
  TDLT4fs16FlowSamePredicateGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id (the runner's label).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1FlowSamePredicateGuardS16Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  System.IOUtils,
  DLT.T4fs16.H2Common;

const
  IdRan = 'SANITY: the linter ran';
  IdAny = 'SANITY: the fixture produces used-before-assignment findings at all';
  IdAnchors = 'SANITY: all eight anchor lines were located';
  IdSame = 'SamePredicate: read under the SAME bare predicate is SILENT';
  IdIfElse = 'SamePredicateIfElse: read in the THEN arm of if..then..ELSE, same predicate, is SILENT';
  IdAsgIfElse = 'SamePredicateAsgIfElse: ASSIGNMENT in the THEN arm of if..then..ELSE, read under same predicate, is SILENT';
  IdTrue = 'CONTROL: TrueUnassigned STILL fires (rule not switched off)';
  IdReasgn = 'CONTROL: FlagReassigned STILL fires (predicate rewritten between the two guards)';
  IdNot = 'CONTROL: NotPredicate STILL fires (`if not P` is not the same predicate)';
  IdElse = 'CONTROL: ElseArm STILL fires (else arm of an ifElse node is guarded by the NEGATION)';
  IdWitness = 'CONTROL: WitnessUnpaired STILL fires (differing predicates are not correlated)';
  SecondOccurrence = 2;

function Body: string;
begin
  Result:= string.Join(#10, ['unit samepred;', '', 'interface', '', 'implementation', '',
    '{ NOTE: every read below is ARITHMETIC (`Sum := Sum + V`), never `Foo(V)`.',
    '  A bare identifier passed as an argument is recorded as a CallDef, not a read,',
    '  so a call-shaped fixture produces NO findings at all and every assertion --',
    '  including the SILENT one -- passes vacuously. That happened on the first',
    '  version of this suite. }', '',
    'procedure SamePredicate(P: Boolean);', 'var', '  V, Sum: Integer;', 'begin', '  Sum := 0;', '  if P then V := 1;', '  if P then Sum := Sum + V;', 'end;', '',
    'procedure TrueUnassigned;', 'var', '  X, Y: Integer;', 'begin', '  Y := X + 1;', '  X := Y;', 'end;', '',
    'procedure FlagReassigned(P, Q: Boolean);', 'var', '  V, Sum: Integer;', 'begin', '  Sum := 0;', '  if P then V := 1;', '  P := Q;', '  if P then Sum := Sum + V;', 'end;', '',
    'procedure NotPredicate(P: Boolean);', 'var', '  V, Sum: Integer;', 'begin', '  Sum := 0;', '  if P then V := 1;', '  if not P then Sum := Sum + V;', 'end;', '',
    'procedure ElseArm(P: Boolean);', 'var', '  V, Sum: Integer;', 'begin', '  Sum := 0;', '  if P then', '    V := 1', '  else', '    Sum := Sum + V;', 'end;', '',
    'procedure WitnessUnpaired(C1, C2: Boolean);', 'var', '  V, Sum: Integer;', '  HaveV : Boolean;', 'begin', '  Sum := 0;', '  HaveV := False;', '  if C1 then HaveV := True;',
    '  if C2 then V := 1;', '  if HaveV then Sum := Sum + V;', 'end;', '',
    'procedure SamePredicateIfElse(Q: Boolean);', 'var', '  W, Tot: Integer;', 'begin', '  Tot := 0;', '  if Q then W := 1;', '  if Q then Tot := Tot + W else Tot := 1;', 'end;', '',
    'procedure SamePredicateAsgIfElse(Q: Boolean);', 'var', '  W, Tot: Integer;', 'begin', '  Tot := 0;', '  if Q then W := 1 else Tot := 2;', '  if Q then Tot := Tot + W;', 'end;', '',
    'end.']) + #10;
end;

procedure TDLT4fs16FlowSamePredicateGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs16-samepred');
  try
    Fx.Put('samepred.pas', Body);
    var Target: string:= Fx.P('samepred.pas');
    var Lines: TArray<string>:= TFile.ReadAllLines(Target);
    // the runner's LineOf: the first line a case-insensitive regex matches, 1-based; -1 when none
    var LineOf: TFunc<string, Integer>:= function(pPattern: string): Integer
      begin
        for var I: Integer:= 0 to High(Lines) do
          if TRegEx.IsMatch(Lines[I], pPattern, [roIgnoreCase]) then Exit(I + 1);
        Result:= -1;
      end;
    var Out_: string:= TH2.Eng(Fx.Work, ['lint', Target]).Both;
    var Ub: TArray<string>:= nil;
    for var L: string in Out_.Replace(#13#10, #10).Split([#10]) do
      if TRegEx.IsMatch(L, 'used-before-assignment', [roIgnoreCase]) then Ub:= Ub + [L];
    var UbText: string:= string.Join(#10, Ub);
    var FiredAt: TFunc<Integer, Boolean>:= function(pLn: Integer): Boolean
      begin
        Result:= False;
        for var L: string in Ub do
          if TRegEx.IsMatch(L, ':' + IntToStr(pLn) + ':', [roIgnoreCase]) then Exit(True);
      end;

    FRec.Add(IdRan, Out_.Trim.Length > 0, Out_);
    FRec.Add(IdAny, Length(Ub) >= 1, Out_);

    var LSame: Integer:= LineOf('if P then Sum := Sum \+ V;');
    var LTrue: Integer:= LineOf('Y := X \+ 1;');
    var LNot: Integer:= LineOf('if not P then Sum := Sum \+ V;');
    var LElse: Integer:= LineOf('^\s{4}Sum := Sum \+ V;');
    var LWitness: Integer:= LineOf('if HaveV then Sum := Sum \+ V;');
    var LIfElse: Integer:= LineOf('if Q then Tot := Tot \+ W else');
    var LAsgIfElse: Integer:= LineOf('if Q then Tot := Tot \+ W;');
    // FlagReassigned's read is the SECOND `if P then Sum := Sum + V;` in the file.
    var LReasgn: Integer:= -1;
    var Seen: Integer:= 0;
    for var I: Integer:= 0 to High(Lines) do
      if TRegEx.IsMatch(Lines[I], 'if P then Sum := Sum \+ V;', [roIgnoreCase]) then
      begin
        Inc(Seen);
        if Seen = SecondOccurrence then
        begin
          LReasgn:= I + 1;
          Break;
        end;
      end;

    FRec.Add(IdAnchors, (LSame > 0) and (LTrue > 0) and (LNot > 0) and (LElse > 0) and (LWitness > 0) and (LIfElse > 0) and (LAsgIfElse > 0),  // dl:ok boolean-expression-complexity@41e8 -- REVIEWED 2026-12-09 DTEST4F: single runner condition kept as one expression for check-for-check parity
      Format('same=%d true=%d not=%d else=%d witness=%d ifelse=%d asgifelse=%d', [LSame, LTrue, LNot, LElse, LWitness, LIfElse, LAsgIfElse]));
    // the suppression
    FRec.Add(IdSame, not FiredAt(LSame), UbText);
    FRec.Add(IdIfElse, not FiredAt(LIfElse), UbText);
    FRec.Add(IdAsgIfElse, not FiredAt(LAsgIfElse), UbText);
    // the controls: each of these must SURVIVE
    FRec.Add(IdTrue, FiredAt(LTrue), UbText);
    FRec.Add(IdReasgn, FiredAt(LReasgn), 'line=' + IntToStr(LReasgn) + #10 + UbText);
    FRec.Add(IdNot, FiredAt(LNot), UbText);
    FRec.Add(IdElse, FiredAt(LElse), UbText);
    FRec.Add(IdWitness, FiredAt(LWitness), UbText);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs16FlowSamePredicateGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs16FlowSamePredicateGuardTest.T1FlowSamePredicateGuardS16Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FlowSamePredicateGuardS16Check', [IdRan, IdAny, IdAnchors, IdSame, IdIfElse, IdAsgIfElse, IdTrue, IdReasgn, IdNot, IdElse, IdWitness]);
  TDUnitX.RegisterTestFixture(TDLT4fs16FlowSamePredicateGuardTest);

end.
