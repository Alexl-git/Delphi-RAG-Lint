unit DLT.T4as4.V152FrameUnitScope;

/// <summary>Twin of run_v152_FRAME_unit_scope.ps1: a rule_overrides entry with exclude_units silences that rule in the named unit only (other rules unchanged), and not in another unit or for another rule.</summary>
/// <remarks>Same 7 checks as the runner: one fixture unit, one spawned `lint &lt;file&gt; --config &lt;cfg&gt; --json` per config; the rule id R is the first baseline finding's rule, as in the runner. Category t4as4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_FRAME_unit_scope.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as4')]
  TDLT4as4V152FrameUnitScopeTest = class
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
    procedure T4UnitScopeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T4as1.Common;

const
  UNIT_NAME = 'UnitScopeFixture';

function RunLint(pFx: TC4Fx; const pCfgJson: string): TArray<TTwinFind>;
begin
  pFx.Put('cfg.json', pCfgJson);
  Result:= TT4.Finds(pFx, ['lint', pFx.P(UNIT_NAME + '.pas'), '--config', pFx.P('cfg.json')]);
end;

function OfRule(const pAll: TArray<TTwinFind>; const pRule: string): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pAll do
    if F.Rule = pRule then
      Inc(Result);
end;

procedure TDLT4as4V152FrameUnitScopeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as4unitscope');
  try
    Fx.Put(UNIT_NAME + '.pas', TT4.Ln(['unit ' + UNIT_NAME + ';', '', 'interface', '', 'procedure DoIt(A, B, C: Integer);', '', 'implementation', '', 'uses SysUtils;', '',
      'procedure DoIt(A, B, C: Integer);', 'var', '  X: Integer;', 'begin', '  try', '    X:= A div 0;', '  except', '  end;', '  with TStringList.Create do Free;', 'end;', '', 'end.']));
    var Base: TArray<TTwinFind>:= RunLint(Fx, '{}');
    FRec.Add('baseline: fixture yields a finding', Length(Base) > 0, 'count=' + IntToStr(Length(Base)));
    if Length(Base) = 0 then
      raise Exception.Create('no baseline finding; cannot continue');  // dl:ok raise-bare-exception@e2d8 -- REVIEWED 2026-12-07 DTEST4A: reviewed fixture/twin code
    var R: string:= Base[0].Rule;
    FRec.Add('baseline: the finding carries a rule id', R <> '', '');
    var BaseR: Integer:= OfRule(Base, R);
    var Excl: TArray<TTwinFind>:= RunLint(Fx, '{ "rule_overrides": { "' + R + '": { "exclude_units": ["' + UNIT_NAME + '"] } } }');
    FRec.Add('exclude R in this unit -> no R finding', OfRule(Excl, R) = 0, 'got ' + IntToStr(OfRule(Excl, R)));
    FRec.Add('exclude R in this unit -> other rules unchanged', Length(Excl) = Length(Base) - BaseR, 'got ' + IntToStr(Length(Excl)) + ', want ' + IntToStr(Length(Base) - BaseR));
    var Other: TArray<TTwinFind>:= RunLint(Fx, '{ "rule_overrides": { "' + R + '": { "exclude_units": ["SomeOtherUnit"] } } }');
    FRec.Add('control: exclude R in another unit -> R stays', OfRule(Other, R) = BaseR, '');
    var OtherRule: TArray<TTwinFind>:= RunLint(Fx, '{ "rule_overrides": { "no-such-rule-xyz": { "exclude_units": ["' + UNIT_NAME + '"] } } }');
    FRec.Add('control: exclude another rule in this unit -> R stays', OfRule(OtherRule, R) = BaseR, '');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as4V152FrameUnitScopeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as4V152FrameUnitScopeTest.T4UnitScopeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4UnitScopeCheck', ['baseline: fixture yields a finding', 'baseline: the finding carries a rule id', 'exclude R in this unit -> no R finding',
    'exclude R in this unit -> other rules unchanged', 'control: exclude R in another unit -> R stays', 'control: exclude another rule in this unit -> R stays']);
  TDUnitX.RegisterTestFixture(TDLT4as4V152FrameUnitScopeTest);

end.
