unit DLT.D2b1.DeepNestingElseForms;

/// <summary>deep-nesting must count an if-with-else (the grammar parses it as exprIf) and must NOT count
/// an else-if chain: six plain / six with trailing else / seven plain / 8-long else-if chain side by
/// side make the else the only variable.</summary>
/// <remarks>Twin of tests\autotest\run_deep_nesting_else_forms.ps1 (5 checks -> 5 tests, same
/// expectations; the lint runs with --rules-dir pointing at the repo rules\ as the runner does).
/// Category d2b1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_deep_nesting_else_forms.ps1 twin.</summary>
  [TestFixture]
  [Category('d2b1')]
  TDLD2bDeepNestingTest = class
  strict private
    FWork: string;
    FOut: string;
    function DepthOf(const pRoutine: string): Integer;
  public
    /// <summary>Lints the fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Baseline: six plain ifs report 6 deep.</summary>
    [Test] procedure SixPlainReportsSix;
    /// <summary>Baseline: seven plain ifs report 7 deep.</summary>
    [Test] procedure SevenPlainReportsSeven;
    /// <summary>Six ifs ending in an if-with-else ALSO report 6 deep.</summary>
    [Test] procedure SixTrailingElseReportsSix;
    /// <summary>The else form is not scored lower than the plain form.</summary>
    [Test] procedure ElseNotLowerThanPlain;
    /// <summary>An 8-long else-if chain is NOT reported as deep nesting.</summary>
    [Test] procedure ElseIfChainNotDeep;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.D2b1.Common,
  DLT.Paths,
  DLT.WorkDir;

function TDLD2bDeepNestingTest.DepthOf(const pRoutine: string): Integer;
begin
  var M: TMatch:= TRegEx.Match(FOut, TRegEx.Escape(pRoutine) + ' nests control structures (\d+) deep');
  Result:= if M.Success then StrToInt(M.Groups[1].Value) else 0;
end;

procedure TDLD2bDeepNestingTest.SetupFixture;
begin
  var Src: string;
  FWork:= TD2b.Stage('deepnest', ['uDN.pas.txt'], Src);
  FOut:= TD2b.Lint(TPath.Combine(Src, 'uDN.pas'), FWork, ['--rules-dir', TDLPaths.Repo('rules')]);
end;

procedure TDLD2bDeepNestingTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2bDeepNestingTest.SixPlainReportsSix;
begin
  Assert.AreEqual(6, DepthOf('SixPlain'), 'SixPlain depth');
end;

procedure TDLD2bDeepNestingTest.SevenPlainReportsSeven;
begin
  Assert.AreEqual(7, DepthOf('SevenPlain'), 'SevenPlain depth');
end;

procedure TDLD2bDeepNestingTest.SixTrailingElseReportsSix;
begin
  Assert.AreEqual(6, DepthOf('SixTrailingElse'), 'SixTrailingElse depth');
end;

procedure TDLD2bDeepNestingTest.ElseNotLowerThanPlain;
begin
  Assert.AreEqual(DepthOf('SixPlain'), DepthOf('SixTrailingElse'), 'else form vs plain form');
end;

procedure TDLD2bDeepNestingTest.ElseIfChainNotDeep;
begin
  Assert.AreEqual(0, DepthOf('LongElseIfChain'), 'LongElseIfChain depth');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2bDeepNestingTest);

end.
