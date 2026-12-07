unit DLT.T4as4.UbaHazardPins;

/// <summary>Twin of run_uba_hazard_pins.ps1: the bare-name oracle of used-before-assignment ignores intrinsics and methods, consults free routines (var param = def, const param = read), with controls that keep the silences honest.</summary>
/// <remarks>Same 7 checks as the runner: one spawned `index` of the fixture folder and one spawned text-mode `lint &lt;file&gt; --db --rules-dir`. Category t4as4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_uba_hazard_pins.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as4')]
  TDLT4as4UbaHazardPinsTest = class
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
    procedure T4HazardPinCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T4as1.Common,
  DLT.T4as3.Common,
  DLT.T4as4.Fixtures;

function Reported(const pText, pLocal: string): Integer;
begin
  Result:= 0;
  for var L: string in pText.Split([#10]) do
    if L.Contains('used-before-assignment') and L.ToLower.Contains('"' + pLocal.ToLower + '"') then
      Inc(Result);
end;

procedure TDLT4as4UbaHazardPinsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as4hazard');
  try
    Fx.Put('uUbaHazards.pas', TT44Fix.UbaHazardPins1);
    var Idx: TDLProcResult:= TT4.Go(Fx, ['index', Fx.Work, '--db', Fx.Db]);
    var IdxText: string:= Idx.Both;
    FRec.Add('SANITY: fixture indexed with no errors', (Idx.ExitCode = 0) and not TRegEx.IsMatch(IdxText, '\b[1-9]\d* errors\b'), IdxText);
    var Out: string:= TT4.Go(Fx, ['lint', Fx.P('uUbaHazards.pas'), '--db', Fx.Db, '--rules-dir', TT43.Rules]).Both;
    var Any: Integer:= 0;
    for var L: string in Out.Split([#10]) do
      if L.Contains('used-before-assignment') then
        Inc(Any);
    FRec.Add('VACUITY: the run produced used-before-assignment findings at all', Any >= 1, 'no findings of this rule -- every silence assertion below would be meaningless');
    FRec.Add('S4  SizeOf(X) is NOT a read -- the never-assigned local stays silent', Reported(Out, 'uHazA') = 0, 'SizeOf is a compile-time type query');
    FRec.Add('S4c CONTROL: the same local in a genuine read position IS reported', Reported(Out, 'uHazB') >= 1, 'if this is 0 the rule is not firing at all');
    FRec.Add('S5  a METHOD may not answer a bare-name call', Reported(Out, 'uHazC') = 0, 'methods must not answer bare names');
    FRec.Add('S5c CONTROL a: a FREE routine with a var param IS consulted (def, silent)', Reported(Out, 'uHazD') = 0, 'bare-name resolution must be restricted to free routines');
    FRec.Add('S5d CONTROL b: a FREE routine with a const param IS consulted (read, reported)', Reported(Out, 'uHazE') >= 1, 'without it S5 and S5c pass for a dead mechanism');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as4UbaHazardPinsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as4UbaHazardPinsTest.T4HazardPinCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4HazardPinCheck', ['SANITY: fixture indexed with no errors', 'VACUITY: the run produced used-before-assignment findings at all',
    'S4  SizeOf(X) is NOT a read -- the never-assigned local stays silent', 'S4c CONTROL: the same local in a genuine read position IS reported',
    'S5  a METHOD may not answer a bare-name call', 'S5c CONTROL a: a FREE routine with a var param IS consulted (def, silent)',
    'S5d CONTROL b: a FREE routine with a const param IS consulted (read, reported)']);
  TDUnitX.RegisterTestFixture(TDLT4as4UbaHazardPinsTest);

end.
