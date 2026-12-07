unit DLT.T4ds1.FlowNilGuardPredicate;

/// <summary>Twin of run_flow_nil_guard_predicate.ps1: used-before-assignment is silent for a read under the SAME nil guard as the assignment (P <> nil / P = nil) and still fires when the guard variable is rewritten, the guard is the opposite, the guard names another variable, or the local is simply unassigned (positive controls).</summary>
/// <remarks>All 8 checks (1:1). Fixture flow_nil_guard_predicate.1.txt; anchor lines are located by regex as the runner does; `lint <file>` stdout+stderr merged. Every engine call is a spawned engine (TT3.Go) in a scratch folder. Category t4ds1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_flow_nil_guard_predicate.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds1')]
  TDLT4ds1FlowNilGuardPredicateTest = class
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
    procedure T1FlowNilGuardPredicateCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4ds1.Common;

/// <summary>1-based line of the first source line matching a regex, -1 when none.</summary>
function LineOf(const pLines: TArray<string>; const pPattern: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if TRegEx.IsMatch(pLines[I], pPattern) then
      Exit(I + 1);
end;

/// <summary>Whether any finding line carries :ln: .</summary>
function FiredAt(const pUb: TArray<string>; pLn: Integer): Boolean;
begin
  Result:= False;
  for var S: string in pUb do
    if S.Contains(':' + IntToStr(pLn) + ':') then
      Exit(True);
end;

procedure TDLT4ds1FlowNilGuardPredicateTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds1nilguard');
  try
    Fx.Put('nilguard.pas', TT4.Fix('flow\flow_nil_guard_predicate.1.txt'));
    var Lines: TArray<string>:= TFile.ReadAllLines(Fx.P('nilguard.pas'));
    var Out: string:= TT3.Go(Fx, ['lint', Fx.P('nilguard.pas')]).Both;
    var Ub: TArray<string>:= nil;
    for var S: string in Out.Split([#10]) do
      if S.Contains('used-before-assignment') then
        Ub:= Ub + [S.TrimRight([#13])];
    var Detail: string:= string.Join(#10, Ub);
    var LSame: Integer:= LineOf(Lines, 'if P <> nil then Sum := Sum \+ V;');
    var LIsNil: Integer:= LineOf(Lines, 'if P = nil then Tot := Tot \+ W;');
    var LRe: Integer:= LineOf(Lines, '\{REWRITTEN\}');
    var LOpp: Integer:= LineOf(Lines, '\{OPPOSITE\}');
    var LOther: Integer:= LineOf(Lines, '\{OTHERVAR\}');
    var LTrue: Integer:= LineOf(Lines, 'Y := X \+ 1;');
    FRec.Add('SANITY: the fixture produces used-before-assignment findings at all', Length(Ub) >= 1, Out);
    FRec.Add('SANITY: all six anchor lines were located', (LSame > 0) and (LIsNil > 0) and (LRe > 0) and (LOpp > 0) and (LOther > 0) and (LTrue > 0),  // dl:ok boolean-expression-complexity@3f2f -- REVIEWED 2026-12-06 DTEST4D: predicate transcribed one to one from the runner check; splitting it would hide the correspondence
      Format('same=%d isnil=%d re=%d opp=%d other=%d true=%d', [LSame, LIsNil, LRe, LOpp, LOther, LTrue]));
    FRec.Add('SameNilGuard: read under the SAME `P <> nil` guard is SILENT', not FiredAt(Ub, LSame), Detail);
    FRec.Add('SameIsNilGuard: read under the SAME `P = nil` guard is SILENT', not FiredAt(Ub, LIsNil), Detail);
    FRec.Add('CONTROL: GuardRewritten STILL fires (P reassigned between the guards)', FiredAt(Ub, LRe), Detail);
    FRec.Add('CONTROL: OppositeNilGuard STILL fires (`= nil` is not `<> nil`)', FiredAt(Ub, LOpp), Detail);
    FRec.Add('CONTROL: OtherVarNilGuard STILL fires (Q <> nil is not P <> nil)', FiredAt(Ub, LOther), Detail);
    FRec.Add('CONTROL: TrueUnassigned STILL fires (rule not switched off)', FiredAt(Ub, LTrue), Detail);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds1FlowNilGuardPredicateTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds1FlowNilGuardPredicateTest.T1FlowNilGuardPredicateCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FlowNilGuardPredicateCheck', ['SANITY: the fixture produces used-before-assignment findings at all', 'SANITY: all six anchor lines were located',
    'SameNilGuard: read under the SAME `P <> nil` guard is SILENT', 'SameIsNilGuard: read under the SAME `P = nil` guard is SILENT',
    'CONTROL: GuardRewritten STILL fires (P reassigned between the guards)', 'CONTROL: OppositeNilGuard STILL fires (`= nil` is not `<> nil`)',
    'CONTROL: OtherVarNilGuard STILL fires (Q <> nil is not P <> nil)', 'CONTROL: TrueUnassigned STILL fires (rule not switched off)']);
  TDUnitX.RegisterTestFixture(TDLT4ds1FlowNilGuardPredicateTest);

end.
