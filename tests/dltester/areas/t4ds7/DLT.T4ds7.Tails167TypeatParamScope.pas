unit DLT.T4ds7.Tails167TypeatParamScope;

/// <summary>Twin of run_v167_TAILS167_typeat_param_scope.ps1: typeat / hover must not answer with ANOTHER routine's parameter or local: a parameter of routine First named Item must not answer Item.BetaField inside routine Second, nor a unit variable shadowed by another routine's parameter, nor a bare token, nor an outer routine's local seen from a nested routine; a param / local counts only when it belongs to a routine enclosing the position (and on a declaration line, the routine declared there).</summary>
/// <remarks>All 12 checks (1:1; the runner's PASS= summary and final PASS lines are not checks). Fixture HijackFixture.pas.txt of this area, indexed into a scratch DB; the token column is its second character, as in the runner. Spawned engine. Category t4ds7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_TAILS167_typeat_param_scope.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds7')]
  TDLT4ds7Tails167TypeatParamScopeTest = class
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
    procedure T1Tails167TypeatParamScopeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  DLT.Process,
  DLT.T3s1.Common,
  System.RegularExpressions,
  DLT.T4ds7.Common;

function TypeAt(pFx: TC4Fx; const pPas, pDb: string; const pLines: TArray<string>; const pMarker, pToken: string): string;
begin
  var Idx: Integer:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains('{ ' + pMarker + ' }') then
    begin
      Idx:= I;
      Break;
    end;
  if Idx < 0 then
    Exit('MARKER-NOT-FOUND ' + pMarker);
  var Col: Integer:= pLines[Idx].IndexOf(pToken) + 2;
  Result:= TT3.Go(pFx, ['typeat', Format('%s:%d:%d', [pPas, Idx + 1, Col]), '--db', pDb]).Both.Replace(#13#10, #10);
end;

function IsResolved(const pOut, pQName: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pOut, 'Resolved:\s+' + TRegEx.Escape(pQName) + '\s*(\r|\n|$)');
end;

procedure TDLT4ds7Tails167TypeatParamScopeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds7typeat');
  try
    Fx.Put('src\HijackFixture.pas', TT47.Fix('HijackFixture.pas.txt'));
    var Pas: string:= Fx.P('src\HijackFixture.pas');
    var Lines: TArray<string>:= TFile.ReadAllLines(Pas);
    var Db: string:= Fx.P('h.sqlite');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    FRec.Add('index fixture exits 0', Ix.ExitCode = 0, Ix.Both);
    // RED: another routine's parameter / local must not answer
    var O: string:= TypeAt(Fx, Pas, Db, Lines, 'second-item', 'BetaField');
    FRec.Add('r1 Second: Item.BetaField -> TBeta.BetaField (not First.Item: TAlpha)', IsResolved(O, 'HijackFixture.TBeta.BetaField'), O);
    O:= TypeAt(Fx, Pas, Db, Lines, 'third-gadget', 'BetaField');
    FRec.Add('r2 Third: Gadget.BetaField -> unit var Gadget: TBeta (not First.Gadget)', IsResolved(O, 'HijackFixture.TBeta.BetaField'), O);
    O:= TypeAt(Fx, Pas, Db, Lines, 'third-bare', 'Pos(');
    FRec.Add('r3 Third: bare Pos is not First.Pos', TRegEx.IsMatch(O, 'Token:\s+Pos') and not O.Contains('HijackFixture.First.Pos'), O);
    O:= TypeAt(Fx, Pas, Db, Lines, 'inner-item', 'BetaField');
    FRec.Add('r4 Inner: Item.BetaField -> Outer local Item: TBeta', IsResolved(O, 'HijackFixture.TBeta.BetaField'), O);
    O:= TypeAt(Fx, Pas, Db, Lines, 'decl-second', 'Item');
    FRec.Add('r5 Second declaration line: Item -> Second.Item', IsResolved(O, 'HijackFixture.Second.Item'), O);
    O:= TypeAt(Fx, Pas, Db, Lines, 'zeta-shade', 'BetaField');
    FRec.Add('r6 Zeta: own param Shade: TBeta shadows unit var Shade: TAlpha (sorts first by name)', IsResolved(O, 'HijackFixture.TBeta.BetaField'), O);
    // controls: the routine's OWN param / local and the unit var still resolve
    O:= TypeAt(Fx, Pas, Db, Lines, 'first-item', 'AlphaField');
    FRec.Add('c1 First: own param Item.AlphaField -> TAlpha.AlphaField', IsResolved(O, 'HijackFixture.TAlpha.AlphaField'), O);
    O:= TypeAt(Fx, Pas, Db, Lines, 'second-bare', 'Item;');
    FRec.Add('c2 Second: bare Item -> Second.Item', IsResolved(O, 'HijackFixture.Second.Item'), O);
    O:= TypeAt(Fx, Pas, Db, Lines, 'third-bare', 'Gadget');
    FRec.Add('c3 Third: bare Gadget -> unit var HijackFixture.Gadget', IsResolved(O, 'HijackFixture.Gadget'), O);
    O:= TypeAt(Fx, Pas, Db, Lines, 'decl-first', 'Item');
    FRec.Add('c4 First declaration line: Item -> First.Item', IsResolved(O, 'HijackFixture.First.Item'), O);
    O:= TypeAt(Fx, Pas, Db, Lines, 'first-gadget', 'AlphaField');
    FRec.Add('c5 First: own param Gadget shadows unit var -> TAlpha.AlphaField', IsResolved(O, 'HijackFixture.TAlpha.AlphaField'), O);
  finally
    Fx.Free;
  end;
end;


procedure TDLT4ds7Tails167TypeatParamScopeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds7Tails167TypeatParamScopeTest.T1Tails167TypeatParamScopeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Tails167TypeatParamScopeCheck', [
    'index fixture exits 0',
    'r1 Second: Item.BetaField -> TBeta.BetaField (not First.Item: TAlpha)',
    'r2 Third: Gadget.BetaField -> unit var Gadget: TBeta (not First.Gadget)',
    'r3 Third: bare Pos is not First.Pos',
    'r4 Inner: Item.BetaField -> Outer local Item: TBeta',
    'r5 Second declaration line: Item -> Second.Item',
    'r6 Zeta: own param Shade: TBeta shadows unit var Shade: TAlpha (sorts first by name)',
    'c1 First: own param Item.AlphaField -> TAlpha.AlphaField',
    'c2 Second: bare Item -> Second.Item',
    'c3 Third: bare Gadget -> unit var HijackFixture.Gadget',
    'c4 First declaration line: Item -> First.Item',
    'c5 First: own param Gadget shadows unit var -> TAlpha.AlphaField']);
  TDUnitX.RegisterTestFixture(TDLT4ds7Tails167TypeatParamScopeTest);

end.