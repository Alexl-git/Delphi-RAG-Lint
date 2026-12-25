unit DLT.T2c1.ConcatInLoopPrecision;

/// <summary>concat-in-loop flags STRING concatenation only: not a loop counter (i := i + 1), not a
/// subtraction, not an array append, not a string reassigned every iteration (L6 reset), and (since
/// Gitea drag-lint#7) not a numeric variable declared in the routine.</summary>
/// <remarks>Twin of tests\autotest\run_concat_in_loop_precision.ps1 (15 checks -> 15 tests, same
/// expectations; lint without --db). Category t2c1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_concat_in_loop_precision.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c1')]
  TDLT2cConcatPrecisionTest = class
  strict private
    FWork: string;
    FPas: string;
    FFired: TArray<Integer>;
    function Ln(const pNeedle: string): Integer;
    procedure MustFire(const pNeedle, pWhy: string);
    procedure MustNotFire(const pNeedle, pWhy: string);
  public
    /// <summary>Lints the fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>All seven fixture statements of the first sections are located.</summary>
    [Test] procedure FixtureStatementsLocated;
    /// <summary>S := S + C fires.</summary>
    [Test] procedure StringPlusCharFires;
    /// <summary>S := S + 'x' fires.</summary>
    [Test] procedure StringPlusLiteralFires;
    /// <summary>i := i + 1 (numeric literal operand) stays silent.</summary>
    [Test] procedure NumericLiteralOperandSilent;
    /// <summary>k := k + 2 (numeric literal operand) stays silent.</summary>
    [Test] procedure NumericLiteralTwoSilent;
    /// <summary>k := k - 1 (not an addition) stays silent.</summary>
    [Test] procedure SubtractionSilent;
    /// <summary>Arr := Arr + [i] (array constructor operand) stays silent.</summary>
    [Test] procedure ArrayAppendSilent;
    /// <summary>All six L6 fixture statements are located.</summary>
    [Test] procedure L6StatementsLocated;
    /// <summary>T reset BEFORE the append in the same pass stays silent (L6).</summary>
    [Test] procedure ResetBeforeSilent;
    /// <summary>W reset AFTER the append in the same pass stays silent (L6).</summary>
    [Test] procedure ResetAfterSilent;
    /// <summary>U accumulated in the same loop and never reset fires (positive control).</summary>
    [Test] procedure NeverResetFires;
    /// <summary>Acc reset only conditionally fires.</summary>
    [Test] procedure ConditionalResetFires;
    /// <summary>A 'reset' that reads the variable (T := Trim(T)) is not one: fires.</summary>
    [Test] procedure SelfReadingResetFires;
    /// <summary>The inner-loop append is not covered by the outer loop's reset: fires.</summary>
    [Test] procedure InnerLoopFires;
    /// <summary>i := i + Count no longer fires: i is declared Integer in the routine (drag-lint#7).</summary>
    [Test] procedure DeclaredNumericVariableSilent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2c1.Common,
  DLT.Engine,
  DLT.WorkDir;

function TDLT2cConcatPrecisionTest.Ln(const pNeedle: string): Integer;
begin
  Result:= TT2c.LineOf(FPas, pNeedle);
  Assert.IsTrue(Result > 0, 'fixture statement located: ' + pNeedle);
end;

procedure TDLT2cConcatPrecisionTest.MustFire(const pNeedle, pWhy: string);
begin
  var L: Integer:= Ln(pNeedle);
  Assert.IsTrue(TT2c.Has(FFired, L), Format('%s (line %d) must fire; fired: %s', [pWhy, L, TT2c.Show(FFired)]));
end;

procedure TDLT2cConcatPrecisionTest.MustNotFire(const pNeedle, pWhy: string);
begin
  var L: Integer:= Ln(pNeedle);
  Assert.IsFalse(TT2c.Has(FFired, L), Format('%s (line %d) must not fire; fired: %s', [pWhy, L, TT2c.Show(FFired)]));
end;

procedure TDLT2cConcatPrecisionTest.SetupFixture;
begin
  var Src: string;
  FWork:= TT2c.Stage('concatprec', ['ConcatPrecision.pas.txt'], Src);
  FPas:= TPath.Combine(Src, 'ConcatPrecision.pas');
  FFired:= TT2c.Fired(TDLEngine.Run(['lint', FPas], FWork).Both, 'concat-in-loop');
end;

procedure TDLT2cConcatPrecisionTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2cConcatPrecisionTest.FixtureStatementsLocated;
begin
  for var N: string in ['S := S + C;', 'S := S + ''x'';', 'i := i + 1;', 'k := k - 1;', 'k := k + 2;',
    'i := i + Count;', 'Arr := Arr + [i];'] do
    Ln(N);
end;

procedure TDLT2cConcatPrecisionTest.L6StatementsLocated;
begin
  for var N: string in ['T := T + IntToStr(j);', 'U := U + ''a'';',
    'W := W + ''c'';', 'Acc := Acc + ''d'';', 'T := T + ''e'';', 'for k2 := 1 to 999 do V := V + ''f'';'] do
    Ln(N);
end;

procedure TDLT2cConcatPrecisionTest.StringPlusCharFires;
begin
  MustFire('S := S + C;', 'S := S + C');
end;

procedure TDLT2cConcatPrecisionTest.StringPlusLiteralFires;
begin
  MustFire('S := S + ''x'';', 'S := S + ''x''');
end;

procedure TDLT2cConcatPrecisionTest.NumericLiteralOperandSilent;
begin
  MustNotFire('i := i + 1;', 'i := i + 1 (numeric literal operand)');
end;

procedure TDLT2cConcatPrecisionTest.NumericLiteralTwoSilent;
begin
  MustNotFire('k := k + 2;', 'k := k + 2 (numeric literal operand)');
end;

procedure TDLT2cConcatPrecisionTest.SubtractionSilent;
begin
  MustNotFire('k := k - 1;', 'k := k - 1 (not an addition)');
end;

procedure TDLT2cConcatPrecisionTest.ArrayAppendSilent;
begin
  MustNotFire('Arr := Arr + [i];', 'Arr := Arr + [i] (array constructor operand)');
end;

procedure TDLT2cConcatPrecisionTest.ResetBeforeSilent;
begin
  MustNotFire('T := T + IntToStr(j);', 'T reset BEFORE in the same pass');
end;

procedure TDLT2cConcatPrecisionTest.ResetAfterSilent;
begin
  MustNotFire('W := W + ''c'';', 'W reset AFTER in the same pass');
end;

procedure TDLT2cConcatPrecisionTest.NeverResetFires;
begin
  MustFire('U := U + ''a'';', 'U same loop never reset (positive control)');
end;

procedure TDLT2cConcatPrecisionTest.ConditionalResetFires;
begin
  MustFire('Acc := Acc + ''d'';', 'Acc reset only conditionally');
end;

procedure TDLT2cConcatPrecisionTest.SelfReadingResetFires;
begin
  MustFire('T := T + ''e'';', 'a reset that READS T is not one');
end;

procedure TDLT2cConcatPrecisionTest.InnerLoopFires;
begin
  MustFire('for k2 := 1 to 999 do V := V + ''f'';', 'the INNER loop append (outer reset does not cover it)');
end;

procedure TDLT2cConcatPrecisionTest.DeclaredNumericVariableSilent;
begin
  MustNotFire('i := i + Count;', 'i := i + Count (i declared Integer in the routine; #not-declared-numeric?)');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2cConcatPrecisionTest);

end.
