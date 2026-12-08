unit DLT.T4ds5.UnusedPublicSymbolOwnUnitTier;

/// <summary>Twin of run_unused_public_symbol_own_unit_tier.ps1: unused-public-symbol own-unit-only tier over tests\lint-project\own-unit-tier: an exported routine referenced only inside its own unit gets a hint (OnlyInternal, wording 'only referenced within its own unit'), a cross-unit use is silent (UsedElsewhere), a never-referenced one keeps the original 'possible dead public API' wording (NeverUsed).</summary>
/// <remarks>6 runner checks -> 6 tests, 1:1 (ids = the runner Check names). Spawned engine (index + lint-all --format json, stdout only); fixture copied. Category t4ds5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unused_public_symbol_own_unit_tier.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds5')]
  TDLT4ds5UnusedPublicSymbolOwnUnitTierTest = class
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
    procedure T1UnusedPublicSymbolOwnUnitTierCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4ds5.Common,
  System.JSON;

const
  IDS: array[0..5] of string = (
    'index exits 0',
    'positive: OnlyInternal reported',
    'positive: tier wording (own unit)',
    'positive: severity hint',
    'negative: UsedElsewhere (cross-unit caller) silent',
    'negative: NeverUsed keeps the dead-API wording');

function Named(const pFindings: TJSONArray; const pName: string): TArray<TJSONValue>;
begin
  Result:= nil;
  if pFindings <> nil then
    for var F: TJSONValue in pFindings do
      if TT5.Rx(TT5.Str(F, 'message'), '\b' + pName + '\b') then
        Result:= Result + [F];
end;

procedure TDLT4ds5UnusedPublicSymbolOwnUnitTierTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds5unusedpublic');
  try
    Fx.CopyFixture('tests\lint-project\own-unit-tier', 'fx');
    var Db: string:= Fx.P('fx.sqlite');
    FRec.Add(IDS[0], TT5.Code(Fx, ['index', Fx.P('fx'), '--db', Db]) = 0);
    var F: TJSONArray:= TT5.JsonArray(Fx, ['lint-all', '--db', Db, '--rule', 'unused-public-symbol', '--format', 'json']);
    try
      var Only: TArray<TJSONValue>:= Named(F, 'OnlyInternal');
      var Used: TArray<TJSONValue>:= Named(F, 'UsedElsewhere');
      var Never: TArray<TJSONValue>:= Named(F, 'NeverUsed');
      FRec.Add(IDS[1], Length(Only) = 1);
      FRec.Add(IDS[2], (Length(Only) = 1) and TT5.Rx(TT5.Str(Only[0], 'message'), 'only referenced within its own unit'));
      FRec.Add(IDS[3], (Length(Only) = 1) and (TT5.Str(Only[0], 'severity') = 'hint'));
      FRec.Add(IDS[4], Length(Used) = 0);
      FRec.Add(IDS[5], (Length(Never) = 1) and TT5.Rx(TT5.Str(Never[0], 'message'), 'possible dead public API')
        and not TT5.Rx(TT5.Str(Never[0], 'message'), 'own unit'));
    finally
      F.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds5UnusedPublicSymbolOwnUnitTierTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds5UnusedPublicSymbolOwnUnitTierTest.T1UnusedPublicSymbolOwnUnitTierCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UnusedPublicSymbolOwnUnitTierCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds5UnusedPublicSymbolOwnUnitTierTest);

end.