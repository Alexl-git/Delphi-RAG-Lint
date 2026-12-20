unit DLT.V171smallfix.RouteMessage;

/// <summary>web-route-any-method on a form file: an action item with an explicit `MethodType = mtAny` is told so; only an item
/// with no MethodType line is told that the line is missing.</summary>
/// <remarks>Reads the fixture tests\lint\sonarcrypto\dfm\webroutes. Category v171smallfix.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The wording of the form-file findings of web-route-any-method.</summary>
  [TestFixture]
  [Category('v171smallfix')]
  TDLV171SmallfixRouteMessageTest = class
  public
    /// <summary>The implicit item says "has no MethodType"; the explicit one says "sets MethodType to mtAny".</summary>
    [Test] procedure MessageMatchesTheItem;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T5bs1.Common;

const
  RULE = 'web-route-any-method';
  FIXTURE = 'tests\lint\sonarcrypto\dfm\webroutes';
  TEXT_MISSING = 'has no MethodType';
  TEXT_EXPLICIT = 'sets MethodType to mtAny';

{ The 1-based line of the `item` whose block names pName. }
function ItemLine(const pDfm: TArray<string>; const pName: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pDfm) do
  begin
    if pDfm[I].Trim = 'item' then
      Result:= I + 1;
    if pDfm[I].Contains('''' + pName + '''') then
      Exit;
  end;
  Assert.Fail('the fixture has no item ' + pName);
end;

procedure TDLV171SmallfixRouteMessageTest.MessageMatchesTheItem;
begin
  var Dfm: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '.dfm'));
  var Fx: TC4Fx:= TC4Fx.Create('v171smallfixroute');
  try
    var Hits: TArray<TTwinFind>:= TT5.OfRule(TT3.Finds(Fx, ['lint', TDLPaths.Repo(FIXTURE + '.pas'), '--enable', RULE]), RULE);
    var Missing: string:= TT5.MsgAt(Hits, ItemLine(Dfm, 'FireAny'));
    var Explicit: string:= TT5.MsgAt(Hits, ItemLine(Dfm, 'FireExplicit'));
    Assert.Contains(Missing, TEXT_MISSING);
    Assert.DoesNotContain(Missing, TEXT_EXPLICIT);
    Assert.Contains(Explicit, TEXT_EXPLICIT);
    Assert.DoesNotContain(Explicit, TEXT_MISSING);
  finally
    Fx.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171SmallfixRouteMessageTest);

end.