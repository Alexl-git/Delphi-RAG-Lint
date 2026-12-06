unit DLT.T4bs1.LargeMagicNumberFloat;

/// <summary>Twin of run_large_magic_number_float.ps1 (owner IDE test 2026-11-02, 1.40): `large-magic-number` reports INTEGER literals only -- an initialised float variable and float statement literals (0.1, 0.01, 1.5e3, 3.14159, 12345.5) never fire, while the bare integer `GInt := 12345` in the same file still does (positive control).</summary>
/// <remarks>Same 4 checks as the runner (one test per Check line). The unit is the runner's here-string verbatim (fixtures\uFloat.pas.txt, line numbers 8 9 15 16 17 18 20 as the runner asserts). `lint --rule large-magic-number --json` is SPAWNED (DLT.T3s1.Common), as the runner runs the exe. Category t4bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_large_magic_number_float.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs1')]
  TDLT4bs1LargeMagicNumberFloatTest = class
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
    procedure T1LargeMagicNumberFloatCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4bs1.Common;

procedure TDLT4bs1LargeMagicNumberFloatTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs1magicfloat');
  try
    TT4.PutFix(Fx, 'uFloat.pas.txt', 'uFloat.pas');
    var Rows: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', Fx.P('uFloat.pas'), '--rule', 'large-magic-number']);
    var Lines: TArray<Integer>:= TT3.LinesOf(Rows, 'large-magic-number');
    FRec.Add('initialised float var 0.1 / 0.01 do NOT fire (lines 8, 9)', not TT3.Has(Lines, 8) and not TT3.Has(Lines, 9), 'a float const literal is reported');  // dl:ok magic-literal@0ae5 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    FRec.Add('float statement literals 0.01 / 1.5e3 / 3.14159 do NOT fire (lines 15-17)',
      not TT3.Has(Lines, 15) and not TT3.Has(Lines, 16) and not TT3.Has(Lines, 17), 'a float literal is reported');  // dl:ok large-magic-number@c712, magic-literal@c712 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    FRec.Add('a large float 12345.5 does NOT fire (line 20)', not TT3.Has(Lines, 20), 'a float literal with a large integer part is reported');  // dl:ok magic-literal@8f20 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    FRec.Add('CONTROL: integer GInt := 12345 STILL fires (line 18)', TT3.Has(Lines, 18),  // dl:ok large-magic-number@648c, magic-literal@648c -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
      'integer literal no longer reported -- the rule was disabled, not scoped; lines=' + TT3.Show(Lines));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs1LargeMagicNumberFloatTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs1LargeMagicNumberFloatTest.T1LargeMagicNumberFloatCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LargeMagicNumberFloatCheck', ['initialised float var 0.1 / 0.01 do NOT fire (lines 8, 9)',
    'float statement literals 0.01 / 1.5e3 / 3.14159 do NOT fire (lines 15-17)', 'a large float 12345.5 does NOT fire (line 20)',
    'CONTROL: integer GInt := 12345 STILL fires (line 18)']);
  TDUnitX.RegisterTestFixture(TDLT4bs1LargeMagicNumberFloatTest);

end.
