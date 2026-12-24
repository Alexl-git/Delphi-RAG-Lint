unit DLT.T2c1.ConcatInLoopNumeric;

/// <summary>concat-in-loop must not report a numeric sum whose type is declared in the routine
/// (Integer / Double / Int64 / Currency, section and inline vars) while string accumulations,
/// Char-built strings and an undeclared field keep firing.</summary>
/// <remarks>Twin of tests\autotest\run_concat_in_loop_numeric.ps1 (6 Checks -> 6 tests, same
/// expectations; lint without --db, --rule concat-in-loop). Category t2c1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_concat_in_loop_numeric.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c1')]
  TDLT2cConcatNumericTest = class
  strict private
    FWork: string;
    FPas: string;
    FFired: TArray<Integer>;
    function Fires(const pMark: string): Boolean;
  public
    /// <summary>Lints the fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>1. Result: Integer sum is not reported.</summary>
    [Test] procedure IntegerResultSumSilent;
    /// <summary>2. Double / Int64 / Currency sums are not reported.</summary>
    [Test] procedure DoubleInt64CurrencySilent;
    /// <summary>3. inline var Acc: Integer sum is not reported.</summary>
    [Test] procedure InlineIntegerSilent;
    /// <summary>4. Control: string accumulations still fire (section, inline typed, inline untyped, Result).</summary>
    [Test] procedure StringAccumulationsFire;
    /// <summary>5. Control: a string built from Chars still fires.</summary>
    [Test] procedure CharBuiltStringFires;
    /// <summary>6. Control: a field (type unknown in the routine) still fires.</summary>
    [Test] procedure UndeclaredFieldFires;
  end;

implementation

uses
  System.IOUtils,
  DLT.T2c1.Common,
  DLT.Engine,
  DLT.WorkDir;

function TDLT2cConcatNumericTest.Fires(const pMark: string): Boolean;
begin
  var L: Integer:= TT2c.MarkLine(FPas, pMark);
  Assert.IsTrue(L > 0, 'marker ' + pMark + ' is in the fixture');
  Result:= TT2c.Has(FFired, L);
end;

procedure TDLT2cConcatNumericTest.SetupFixture;
begin
  var Src: string;
  FWork:= TT2c.Stage('concatnum', ['Fx7.pas.txt'], Src);
  FPas:= TPath.Combine(Src, 'Fx7.pas');
  FFired:= TT2c.Fired(TDLEngine.Run(['lint', FPas, '--rule', 'concat-in-loop'], FWork).Both, 'concat-in-loop');
end;

procedure TDLT2cConcatNumericTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2cConcatNumericTest.IntegerResultSumSilent;
begin
  Assert.IsTrue(Fires('STR_SEC'), 'control: a string accumulation fires in this run, so the silence below is real');
  Assert.IsFalse(Fires('NUM_SUMI'), 'Result: Integer sum must not be reported; fired: ' + TT2c.Show(FFired));
end;

procedure TDLT2cConcatNumericTest.DoubleInt64CurrencySilent;
begin
  Assert.IsTrue(Fires('STR_SEC'), 'control: a string accumulation fires in this run, so the silence below is real');
  Assert.IsFalse(Fires('NUM_SUMD'), 'Double sum must not be reported');
  Assert.IsFalse(Fires('NUM_SUML'), 'Int64 sum must not be reported');
  Assert.IsFalse(Fires('NUM_SUMC'), 'Currency sum must not be reported');
end;

procedure TDLT2cConcatNumericTest.InlineIntegerSilent;
begin
  Assert.IsTrue(Fires('STR_SEC'), 'control: a string accumulation fires in this run, so the silence below is real');
  Assert.IsFalse(Fires('NUM_INLINE'), 'inline Integer sum must not be reported');
end;

procedure TDLT2cConcatNumericTest.StringAccumulationsFire;
begin
  Assert.IsTrue(Fires('STR_SEC'), 'section string var must fire');
  Assert.IsTrue(Fires('STR_INL'), 'inline typed string var must fire');
  Assert.IsTrue(Fires('STR_UNTYPED'), 'inline untyped string var must fire');
  Assert.IsTrue(Fires('STR_RES'), 'Result: string must fire');
end;

procedure TDLT2cConcatNumericTest.CharBuiltStringFires;
begin
  Assert.IsTrue(Fires('CHR'), 'a string built from Chars must fire');
end;

procedure TDLT2cConcatNumericTest.UndeclaredFieldFires;
begin
  Assert.IsTrue(Fires('FIELD'), 'a field (unknown type) must fire');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2cConcatNumericTest);

end.
