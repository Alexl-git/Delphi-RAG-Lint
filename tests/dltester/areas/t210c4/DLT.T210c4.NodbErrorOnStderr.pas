unit DLT.T210c4.NodbErrorOnStderr;

/// <summary>The shared "no --db was given and no project database resolves here" refusal (outline, slice, impact) goes to STDERR, never stdout, and the exit code stays 2.</summary>
/// <remarks>Twin of tests\autotest\run_nodb_error_on_stderr.ps1 (3 verbs x 3 checks + the finish check: 3 TestCase rows per check). Each verb runs in a fresh scratch folder that no manifest section covers. Category t210c4.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>run_nodb_error_on_stderr.ps1 twin.</summary>
  [TestFixture]
  [Category('t210c4')]
  TDLT210c4NodbErrorOnStderrTest = class
  strict private
    FWork: string;
    FRuns: TDictionary<string, TDLRunResult>;
    FFailed: TDictionary<string, string>;
    function RunOf(const pVerb: string): TDLRunResult;
    function WhyNot(const pVerb: string): string;
  public
    /// <summary>Writes the unit, runs the three verbs once each.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the results and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The verb finished (no timeout, no escaped exception).</summary>
    /// <param name="pVerb">Verb under test (the [TestCase] value).</param>
    [Test]
    [TestCase('outline', 'outline')]
    [TestCase('slice', 'slice')]
    [TestCase('impact', 'impact')]
    procedure Finished(const pVerb: string);
    /// <summary>P: POSITIVE CONTROL: exit 2 and the refusal text appears on one of the two streams.</summary>
    /// <param name="pVerb">Verb under test (the [TestCase] value).</param>
    [Test]
    [TestCase('outline', 'outline')]
    [TestCase('slice', 'slice')]
    [TestCase('impact', 'impact')]
    procedure ExitTwoAndRefusalPrinted(const pVerb: string);
    /// <summary>S: the refusal is on stderr.</summary>
    /// <param name="pVerb">Verb under test (the [TestCase] value).</param>
    [Test]
    [TestCase('outline', 'outline')]
    [TestCase('slice', 'slice')]
    [TestCase('impact', 'impact')]
    procedure RefusalOnStderr(const pVerb: string);
    /// <summary>O: stdout carries no ERROR line.</summary>
    /// <param name="pVerb">Verb under test (the [TestCase] value).</param>
    [Test]
    [TestCase('outline', 'outline')]
    [TestCase('slice', 'slice')]
    [TestCase('impact', 'impact')]
    procedure StdoutHasNoErrorLine(const pVerb: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.WorkDir;

const
  REFUSAL = 'no --db was given and no project database resolves here';

function TDLT210c4NodbErrorOnStderrTest.WhyNot(const pVerb: string): string;
begin
  if not FFailed.TryGetValue(pVerb, Result) then
    Result:= '';
end;

function TDLT210c4NodbErrorOnStderrTest.RunOf(const pVerb: string): TDLRunResult;
begin
  Assert.IsTrue(FRuns.TryGetValue(pVerb, Result), pVerb + ' did not finish: ' + WhyNot(pVerb));
end;

procedure TDLT210c4NodbErrorOnStderrTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t210c4nodb');
  FRuns:= TDictionary<string, TDLRunResult>.Create;
  FFailed:= TDictionary<string, string>.Create;
  var Unit1: string:= TPath.Combine(FWork, 'uX.pas');
  TDLWorkDir.WriteAsciiCrlf(Unit1, 'unit uX;' + sLineBreak + 'interface' + sLineBreak + 'implementation' + sLineBreak + 'end.' + sLineBreak);
  var Verbs: TArray<TArray<string>>:= [['outline', '--file', Unit1], ['slice', '--qname', 'uX.Nothing'], ['impact', '--qname', 'uX.Nothing']];
  for var A: TArray<string> in Verbs do
    try
      FRuns.Add(A[0], TDLEngine.Run(A, FWork));
    except
      on E: Exception do
        FFailed.Add(A[0], E.ClassName + ': ' + E.Message);
    end;
end;

procedure TDLT210c4NodbErrorOnStderrTest.TearDownFixture;
begin
  FRuns.Free;
  FFailed.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT210c4NodbErrorOnStderrTest.Finished(const pVerb: string);
begin
  Assert.IsTrue(FRuns.ContainsKey(pVerb), pVerb + ' finished: ' + WhyNot(pVerb));
end;

procedure TDLT210c4NodbErrorOnStderrTest.ExitTwoAndRefusalPrinted(const pVerb: string);
begin
  var R: TDLRunResult:= RunOf(pVerb);
  Assert.IsTrue((R.ExitCode = 2) and (R.StdOut + R.StdErr).Contains(REFUSAL), Format('exit=%d out=[%s] err=[%s]', [R.ExitCode, R.StdOut, R.StdErr]));
end;

procedure TDLT210c4NodbErrorOnStderrTest.RefusalOnStderr(const pVerb: string);
begin
  var R: TDLRunResult:= RunOf(pVerb);
  Assert.IsTrue(R.StdErr.Contains(REFUSAL), 'err=[' + R.StdErr + ']');
end;

procedure TDLT210c4NodbErrorOnStderrTest.StdoutHasNoErrorLine(const pVerb: string);
begin
  var R: TDLRunResult:= RunOf(pVerb);
  Assert.IsFalse(TRegEx.IsMatch(R.StdOut, '(?m)^ERROR'), 'out=[' + R.StdOut + ']');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT210c4NodbErrorOnStderrTest);

end.
