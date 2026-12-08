unit DLT.T4as3.ReviewMarkerStaleAllRules;

/// <summary>Twin of run_review_marker_stale_all_rules.ps1: one `// dl:ok` line carrying stale hashes for TWO rules reports review-marker-stale for BOTH in the same lint-all pass (the one-hint-per-marker dedup must not drop the second rule).</summary>
/// <remarks>Same 4 checks as the runner; the engine is SPAWNED (`index`, then `lint-all --json`). The fixture is the runner's: 6 nesting levels and 25 extra decisions on line 9. Category t4as3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_review_marker_stale_all_rules.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as3')]
  TDLT4as3ReviewMarkerStaleAllRulesTest = class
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
    procedure T1StaleAllRulesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T4as1.Common,
  DLT.T4as3.Common;

const
  MARKER_LINE = 9;

function CountAt(const pAll: TArray<TTwinFind>; const pRule: string; pLine: Integer): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pAll do
    if (F.Rule = pRule) and (F.Line = pLine) then
      Inc(Result);
end;

function StaleMsgCount(const pAll: TArray<TTwinFind>; const pRuleQuoted: string): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pAll do
    if (F.Rule = 'review-marker-stale') and (F.Line = MARKER_LINE) and TT43.Rx(F.Msg, pRuleQuoted) then
      Inc(Result);
end;

procedure TDLT4as3ReviewMarkerStaleAllRulesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as3rmstaleall');
  try
    var Ifs: string:= '';
    for var I: Integer:= 1 to 25 do  // dl:ok large-magic-number@3df2, magic-literal@3df2 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
      Ifs:= Ifs + (if Ifs = '' then '' else #13#10) + '  if A = ' + IntToStr(I) + ' then Inc(R);';
    Fx.Put('uM.pas', 'unit uM;'#13#10#13#10'interface'#13#10#13#10'function Deep(A: Integer): Integer;'#13#10#13#10'implementation'#13#10#13#10 +
      'function Deep(A: Integer): Integer;  // dl:ok deep-nesting@abcd, cyclomatic-complexity@abcd -- review'#13#10 +
      'var R: Integer;'#13#10'begin'#13#10'  R:= 0;'#13#10'  if A > 0 then'#13#10'    if A > 1 then'#13#10'      if A > 2 then'#13#10 +
      '        if A > 3 then'#13#10'          if A > 4 then'#13#10'            if A > 5 then'#13#10'              Inc(R);'#13#10 +
      Ifs + #13#10'  Result:= R;'#13#10'end;'#13#10#13#10'end.'#13#10);
    var Db: string:= Fx.P('fx.sqlite');
    TT4.Go(Fx, ['index', Fx.Work, '--db', Db]);
    var All: TArray<TTwinFind>:= TT4.Finds(Fx, ['lint-all', '--db', Db]);
    var Stale: Integer:= CountAt(All, 'review-marker-stale', MARKER_LINE);
    FRec.Add('P1 POSITIVE CONTROL both metric findings fire on line 9', (CountAt(All, 'deep-nesting', MARKER_LINE) = 1) and (CountAt(All, 'cyclomatic-complexity', MARKER_LINE) = 1),
      'the fixture no longer trips both rules -- T1 would prove nothing');
    FRec.Add('P2 POSITIVE CONTROL at least one stale hint is reported', Stale >= 1, 'no review-marker-stale at all');
    FRec.Add('T1 the deep-nesting marker is reported stale', StaleMsgCount(All, '"deep-nesting"') = 1, 'stale hints on line 9: ' + IntToStr(Stale));
    FRec.Add('T2 the cyclomatic-complexity marker is reported stale in the SAME pass', StaleMsgCount(All, '"cyclomatic-complexity"') = 1, 'only ' + IntToStr(Stale) + ' stale hint(s)');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as3ReviewMarkerStaleAllRulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as3ReviewMarkerStaleAllRulesTest.T1StaleAllRulesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1StaleAllRulesCheck', ['P1 POSITIVE CONTROL both metric findings fire on line 9', 'P2 POSITIVE CONTROL at least one stale hint is reported',
    'T1 the deep-nesting marker is reported stale', 'T2 the cyclomatic-complexity marker is reported stale in the SAME pass']);
  TDUnitX.RegisterTestFixture(TDLT4as3ReviewMarkerStaleAllRulesTest);

end.
