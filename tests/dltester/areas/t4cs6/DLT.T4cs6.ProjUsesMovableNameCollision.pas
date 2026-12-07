unit DLT.T4cs6.ProjUsesMovableNameCollision;

/// <summary>Twin of run_v1511_PROJ_uses_movable_name_collision.ps1 (v1511 lane PROJ, R5): uses-movable-to-implementation must not credit a unit for a NAME it merely shares with a parameter or local of the audited file. Fixture tests\lint-project\uses-movable-name-collision: uPlib (PProc called in the implementation) is flagged (positive control), uQcoll and uRcoll (they declare only a parameter named like one uMain names) stay silent.</summary>
/// <remarks>4 runner checks -> 4 tests, 1:1 (ids = the runner Check names). The fixture files are copied (top level only, as the runner copies them) into a scratch folder, indexed by the spawned engine and read back with lint-all --rule --format json. Category t4cs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_PROJ_uses_movable_name_collision.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs6')]
  TDLT4cs6ProjUsesMovableNameCollisionTest = class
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
    procedure T4cs6ProjUmnc_Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4cs6.Common;

const
  ID_INDEX = 'index exits 0';
  ID_PLIB = 'positive: uPlib (PProc called in the implementation) flagged';
  ID_QCOLL = 'negative: uQcoll (shares only the parameter name V) silent';
  ID_RCOLL = 'negative: uRcoll (shares only the parameter name X) silent';
  RULE = 'uses-movable-to-implementation';

/// <summary>Number of findings whose message starts with a unit name followed by a word boundary.</summary>
function Hits(const pAll: TArray<TTwinFind>; const pUnit: string): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pAll do
    if TT4cs6.Rx(F.Msg, '^' + pUnit + '\b') then
      Inc(Result);
end;

procedure TDLT4cs6ProjUsesMovableNameCollisionTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs6umnc');
  try
    Fx.CopyFixture('tests\lint-project\uses-movable-name-collision', 'fx');
    var Idx: Integer:= TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Fx.P('fx.sqlite')]).ExitCode;
    FRec.Add(ID_INDEX, Idx = 0, 'exit ' + IntToStr(Idx));
    var All: TArray<TTwinFind>:= TTwinKit.FindsOf(TT3.Go(Fx, ['lint-all', '--db', Fx.P('fx.sqlite'), '--rule', RULE, '--format', 'json']).StdOut);
    var Mine: TArray<TTwinFind>:= nil;
    for var F: TTwinFind in All do
      if SameText(F.Rule, RULE) then
        Mine:= Mine + [F];
    FRec.Add(ID_PLIB, Hits(Mine, 'uPlib') = 1, TTwinKit.Join(TTwinKit.Keys(Mine)));
    FRec.Add(ID_QCOLL, Hits(Mine, 'uQcoll') = 0, TTwinKit.Join(TTwinKit.Keys(Mine)));
    FRec.Add(ID_RCOLL, Hits(Mine, 'uRcoll') = 0, TTwinKit.Join(TTwinKit.Keys(Mine)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs6ProjUsesMovableNameCollisionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs6ProjUsesMovableNameCollisionTest.T4cs6ProjUmnc_Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs6ProjUmnc_Check', [
    ID_INDEX,
    ID_PLIB,
    ID_QCOLL,
    ID_RCOLL]);
  TDUnitX.RegisterTestFixture(TDLT4cs6ProjUsesMovableNameCollisionTest);

end.
