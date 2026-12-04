unit DLT.T2e1.Ex3LintUsesInclude;

/// <summary>`lint` of a unit whose uses clause is `{$I FfIncUses.inc}` reports no parser-error / syntax-error, while a genuinely broken file still does (positive control).</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (2 Checks -> 2 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_ex3_lint_uses_include.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e1')]
  TDLT2eEx3LintUsesIncludeTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>U1: FfIncA.pas lints with no parser-error / syntax-error.</summary>
    [Test] procedure IncludeUsesLintsClean;
    /// <summary>C1 control: BrokenSyntax.pas still reports a parser-error / syntax-error.</summary>
    [Test] procedure ControlBrokenSyntaxStillReports;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

function SyntaxFindings(const pFile: string; out pParsed: Boolean): Integer;
begin
  var F: TDLFindings:= TDLJson.Findings(TT2e.Eng(['lint', pFile, '--json']).StdOut);
  pParsed:= F.Parsed;
  Result:= F.CountOf('parser-error') + F.CountOf('syntax-error');
end;

procedure TDLT2eEx3LintUsesIncludeTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('ex3inc');
  var Ok: Boolean;
  var N: Integer:= SyntaxFindings(TDLPaths.Repo('tests\fixtures\file-facts-149\facts\FfIncA.pas'), Ok);
  FO.Rec('IncludeUsesLintsClean', Ok and (N = 0), 'parsed=' + BoolToStr(Ok, True) + ' findings=' + IntToStr(N));
  N:= SyntaxFindings(TDLPaths.Repo('tests\fixtures\BrokenSyntax.pas'), Ok);
  FO.Rec('ControlBrokenSyntaxStillReports', Ok and (N > 0), 'parsed=' + BoolToStr(Ok, True) + ' count=' + IntToStr(N));
end;

procedure TDLT2eEx3LintUsesIncludeTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2eEx3LintUsesIncludeTest.IncludeUsesLintsClean;
begin
  FO.Expect('IncludeUsesLintsClean');
end;

procedure TDLT2eEx3LintUsesIncludeTest.ControlBrokenSyntaxStillReports;
begin
  FO.Expect('ControlBrokenSyntaxStillReports');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2eEx3LintUsesIncludeTest);

end.
