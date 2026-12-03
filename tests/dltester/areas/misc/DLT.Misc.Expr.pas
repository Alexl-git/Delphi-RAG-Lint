unit DLT.Misc.Expr;

/// <summary>The {$IF expr} evaluator, driven through `dump-pp-eval`: defined(), and/or/not, bare
/// identifiers, numeric comparison, parentheses, and the conservative false on garbage.</summary>
/// <remarks>Twin of tests\preprocess\run_expr.ps1 (11 checks -> 11 tests, same expressions and
/// expected answers). Category misc.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_expr.ps1 twin.</summary>
  [TestFixture]
  [Category('misc')]
  TDLMiscExprTest = class
  strict private
    FWork: string;
    function Eval(const pExpr, pDefines, pNumeric: string): string;
  public
    /// <summary>Makes the scratch working directory.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>defined(WIN64) with WIN64 defined is true.</summary>
    [Test] procedure DefinedTrue;
    /// <summary>defined(LINUX) with WIN64 defined is false.</summary>
    [Test] procedure DefinedFalse;
    /// <summary>and: both defined is true.</summary>
    [Test] procedure AndBothDefined;
    /// <summary>and: one undefined is false.</summary>
    [Test] procedure AndOneUndefined;
    /// <summary>not defined(LINUX) is true.</summary>
    [Test] procedure NotDefined;
    /// <summary>A bare defined identifier is true.</summary>
    [Test] procedure BareDefined;
    /// <summary>A bare undefined identifier is false.</summary>
    [Test] procedure BareUndefined;
    /// <summary>CompilerVersion >= 37 with numeric 37 is true.</summary>
    [Test] procedure NumericGreaterEqualTrue;
    /// <summary>CompilerVersion >= 38 with numeric 37 is false.</summary>
    [Test] procedure NumericGreaterEqualFalse;
    /// <summary>A parenthesised or is true.</summary>
    [Test] procedure ParenthesisedOr;
    /// <summary>Garbage evaluates to the conservative false.</summary>
    [Test] procedure GarbageIsFalse;
  end;

implementation

uses
  System.SysUtils,
  DLT.Engine,
  DLT.WorkDir;

function TDLMiscExprTest.Eval(const pExpr, pDefines, pNumeric: string): string;
begin
  var Args: TArray<string>:= ['dump-pp-eval', '--expr', pExpr];
  for var D: string in pDefines.Split([';'], TStringSplitOptions.ExcludeEmpty) do
    Args:= Args + ['--define', D];
  for var N: string in pNumeric.Split([';'], TStringSplitOptions.ExcludeEmpty) do
    Args:= Args + ['--numeric', N];
  Result:= TDLEngine.Run(Args, FWork).StdOut.Trim.ToLower;
end;

procedure TDLMiscExprTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('expr');
end;

procedure TDLMiscExprTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLMiscExprTest.DefinedTrue;
begin
  Assert.AreEqual('true', Eval('defined(WIN64)', 'WIN64', ''));
end;

procedure TDLMiscExprTest.DefinedFalse;
begin
  Assert.AreEqual('false', Eval('defined(LINUX)', 'WIN64', ''));
end;

procedure TDLMiscExprTest.AndBothDefined;
begin
  Assert.AreEqual('true', Eval('defined(WIN64) and defined(UNICODE)', 'WIN64;UNICODE', ''));
end;

procedure TDLMiscExprTest.AndOneUndefined;
begin
  Assert.AreEqual('false', Eval('defined(WIN64) and defined(LINUX)', 'WIN64;UNICODE', ''));
end;

procedure TDLMiscExprTest.NotDefined;
begin
  Assert.AreEqual('true', Eval('not defined(LINUX)', 'WIN64', ''));
end;

procedure TDLMiscExprTest.BareDefined;
begin
  Assert.AreEqual('true', Eval('WIN64', 'WIN64', ''));
end;

procedure TDLMiscExprTest.BareUndefined;
begin
  Assert.AreEqual('false', Eval('LINUX', 'WIN64', ''));
end;

procedure TDLMiscExprTest.NumericGreaterEqualTrue;
begin
  Assert.AreEqual('true', Eval('CompilerVersion >= 37', '', 'CompilerVersion=37'));
end;

procedure TDLMiscExprTest.NumericGreaterEqualFalse;
begin
  Assert.AreEqual('false', Eval('CompilerVersion >= 38', '', 'CompilerVersion=37'));
end;

procedure TDLMiscExprTest.ParenthesisedOr;
begin
  Assert.AreEqual('true', Eval('(defined(LINUX) or defined(WIN64))', 'WIN64', ''));
end;

procedure TDLMiscExprTest.GarbageIsFalse;
begin
  Assert.AreEqual('false', Eval('@#$%', '', ''));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLMiscExprTest);

end.
