unit DLT.Misc.ExprExt;

/// <summary>The {$IF} evaluator's constant-expression surface beyond defined(): arithmetic, unary
/// minus, xor, string compare and concatenation, True/False, Ord, SizeOf/High/Low, Declared().</summary>
/// <remarks>Twin of tests\preprocess\run_expr_ext.ps1 (33 checks -> 33 tests, one TestCase per
/// old T line, same expected answers). Category misc.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_expr_ext.ps1 twin.</summary>
  [TestFixture]
  [Category('misc')]
  TDLMiscExprExtTest = class
  strict private
    FWork: string;
  public
    /// <summary>Makes the scratch working directory.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Evaluates one expression through dump-pp-eval and compares the true/false answer.</summary>
    /// <param name="pExpr">The expression.</param>
    /// <param name="pWant">Expected 'true' or 'false'.</param>
    /// <param name="pDefines">Semicolon-separated --define symbols.</param>
    /// <param name="pNumeric">Semicolon-separated --numeric K=V pairs.</param>
    [Test]
    [TestCase('1+2*3=7', '1 + 2 * 3 = 7|true|-|-', '|')]
    [TestCase('paren mul', '(1 + 2) * 3 = 9|true|-|-', '|')]
    [TestCase('div', '10 div 3 = 3|true|-|-', '|')]
    [TestCase('mod', '10 mod 3 = 1|true|-|-', '|')]
    [TestCase('sub lt', '7 - 10 < 0|true|-|-', '|')]
    [TestCase('unary minus', '-2 < 0|true|-|-', '|')]
    [TestCase('neg paren', '-(2 + 1) = -3|true|-|-', '|')]
    [TestCase('numeric mul true', 'X * 2 = 6|true|-|X=3', '|')]
    [TestCase('numeric mul false', 'X * 2 = 7|false|-|X=3', '|')]
    [TestCase('int xor', '(1 xor 3) = 2|true|-|-', '|')]
    [TestCase('bool xor tf', 'True xor False|true|-|-', '|')]
    [TestCase('bool xor tt', 'True xor True|false|-|-', '|')]
    [TestCase('True', 'True|true|-|-', '|')]
    [TestCase('not False', 'not False|true|-|-', '|')]
    [TestCase('str lt', '''abc'' < ''abd''|true|-|-', '|')]
    [TestCase('str eq', '''ab'' = ''ab''|true|-|-', '|')]
    [TestCase('str concat', '''a'' + ''b'' = ''ab''|true|-|-', '|')]
    [TestCase('str ne', '''ab'' <> ''ab''|false|-|-', '|')]
    [TestCase('Ord char', 'Ord(''A'') = 65|true|-|-', '|')]
    [TestCase('Ord True', 'Ord(True) = 1|true|-|-', '|')]
    [TestCase('SizeOf Integer', 'SizeOf(Integer) = 4|true|-|-', '|')]
    [TestCase('SizeOf Int64', 'SizeOf(Int64) = 8|true|-|-', '|')]
    [TestCase('High Byte', 'High(Byte) = 255|true|-|-', '|')]
    [TestCase('Low ShortInt', 'Low(ShortInt) = -128|true|-|-', '|')]
    [TestCase('High Integer', 'High(Integer) = 2147483647|true|-|-', '|')]
    [TestCase('SizeOf Pointer x64', 'SizeOf(Pointer) = 8|true|CPUX64|-', '|')]
    [TestCase('SizeOf Pointer x86', 'SizeOf(Pointer) = 4|true|CPUX86|-', '|')]
    [TestCase('SizeOf NativeInt x64', 'SizeOf(NativeInt) = 8|true|CPUX64|-', '|')]
    [TestCase('Declared Integer', 'Declared(Integer)|true|-|-', '|')]
    [TestCase('Declared CompilerVersion', 'Declared(CompilerVersion)|true|-|CompilerVersion=37', '|')]
    [TestCase('Declared NoSuchThing', 'Declared(NoSuchThing)|false|-|-', '|')]
    [TestCase('CompilerVersion ge', 'CompilerVersion >= 37|true|-|CompilerVersion=37', '|')]
    [TestCase('defined and CompilerVersion', 'defined(WIN64) and (CompilerVersion + 1 > 37)|true|WIN64|CompilerVersion=37', '|')]
    procedure Eval(const pExpr, pWant, pDefines, pNumeric: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Engine,
  DLT.WorkDir;

procedure TDLMiscExprExtTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('exprext');
end;

procedure TDLMiscExprExtTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLMiscExprExtTest.Eval(const pExpr, pWant, pDefines, pNumeric: string);
begin
  var Args: TArray<string>:= ['dump-pp-eval', '--expr', pExpr];
  for var D: string in (if pDefines = '-' then '' else pDefines).Split([';'], TStringSplitOptions.ExcludeEmpty) do
    Args:= Args + ['--define', D];
  for var N: string in (if pNumeric = '-' then '' else pNumeric).Split([';'], TStringSplitOptions.ExcludeEmpty) do
    Args:= Args + ['--numeric', N];
  var Got: string:= TDLEngine.Run(Args, FWork).StdOut.Trim.ToLower;
  Assert.AreEqual(pWant, Got, pExpr);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLMiscExprExtTest);

end.
