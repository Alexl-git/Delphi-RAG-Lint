unit DLT.T4as4.V151IncSealForward;

/// <summary>Twin of run_v151_INC_seal_forward.ps1: is-never-true fires on a forward-declared sealed class used as an is-target (bare and unit-qualified), not on a non-sealed forward, still fires on the earlier sealed shapes, and is silent when the rule is disabled.</summary>
/// <remarks>Same 6 checks as the runner: the two fixture units are copied from tests\autotest\fixtures, one spawned `index`, four spawned `lint &lt;file&gt; --db --json`. Category t4as4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v151_INC_seal_forward.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as4')]
  TDLT4as4V151IncSealForwardTest = class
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
    procedure T4SealForwardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T4as1.Common;

function IsNeverTrueLines(pFx: TC4Fx; const pFile: string; const pExtra: array of string): TArray<Integer>;
begin
  var A: TArray<string>:= ['lint', pFile, '--db', pFx.Db];
  if Length(pExtra) > 0 then
    for var S: string in pExtra do
      A:= A + [S]
  else
    A:= A + ['--rule', 'is-never-true'];
  Result:= nil;
  for var F: TTwinFind in TT4.Finds(pFx, A) do
    if F.Rule = 'is-never-true' then
      Result:= Result + [F.Line];
end;

function Has(const pList: TArray<Integer>; pLine: Integer): Boolean;
begin
  Result:= False;
  for var L: Integer in pList do
    if L = pLine then
      Exit(True);
end;

function Show(const pList: TArray<Integer>): string;
begin
  Result:= '';
  for var L: Integer in pList do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(L);
end;

procedure TDLT4as4V151IncSealForwardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as4sealfwd');
  try
    TTwinKit.CopyOne(Fx, 'tests\autotest\fixtures\v151-EXT\uSealShapes.pas', 'fx');
    TTwinKit.CopyOne(Fx, 'tests\autotest\fixtures\v151-INC\uSealFwd.pas', 'fx');
    TT4.Go(Fx, ['index', Fx.P('fx'), '--db', Fx.Db]);
    var A: TArray<Integer>:= IsNeverTrueLines(Fx, Fx.P('fx\uSealShapes.pas'), []);
    FRec.Add('uSealShapes: line 45 (F is TShFwd, forward of a sealed class) fires', Has(A, 45), Show(A));  // dl:ok large-magic-number@2bfb, magic-literal@2bfb -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('uSealShapes: lines 41-44 still fire', Has(A, 41) and Has(A, 42) and Has(A, 43) and Has(A, 44), Show(A));  // dl:ok large-magic-number@4003, magic-literal@4003 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    var B: TArray<Integer>:= IsNeverTrueLines(Fx, Fx.P('fx\uSealFwd.pas'), []);
    FRec.Add('uSealFwd: line 30 (bare forward name) fires', Has(B, 30), Show(B));  // dl:ok magic-literal@2bbb -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('uSealFwd: line 31 (unit-qualified forward name) fires', Has(B, 31), Show(B));  // dl:ok large-magic-number@efb0, magic-literal@efb0 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('control: line 32 (forward of a class that is not sealed) does not fire', not Has(B, 32), Show(B));  // dl:ok magic-literal@c137 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
    var C: TArray<Integer>:= IsNeverTrueLines(Fx, Fx.P('fx\uSealFwd.pas'), ['--disable', 'is-never-true']);
    FRec.Add('positive control: rule disabled -> no finding', Length(C) = 0, Show(C));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as4V151IncSealForwardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as4V151IncSealForwardTest.T4SealForwardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4SealForwardCheck', ['uSealShapes: line 45 (F is TShFwd, forward of a sealed class) fires', 'uSealShapes: lines 41-44 still fire',
    'uSealFwd: line 30 (bare forward name) fires', 'uSealFwd: line 31 (unit-qualified forward name) fires', 'control: line 32 (forward of a class that is not sealed) does not fire',
    'positive control: rule disabled -> no finding']);
  TDUnitX.RegisterTestFixture(TDLT4as4V151IncSealForwardTest);

end.
