unit DLT.V311refact.AllowNoFinding;

/// <summary>2.11 REFACT311: `allow` writes no marker where the rule reports nothing.</summary>
/// <remarks>Category v311refact.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Each test has a unit of its own in a folder of its own.</summary>
  [TestFixture]
  [Category('v311refact')]
  TDLV311AllowNoFindingTest = class
  strict private
    FWork: string;
    FFile: string;
    procedure Put(const pText: string);
  public
    /// <summary>Makes the folder and the unit.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A line without the finding: exit 1, the line that has it is named, the file is untouched.</summary>
    /// <param name="pApply">With --apply.</param>
    [Test]
    [TestCase('a dry run', 'False')]
    [TestCase('written', 'True')]
    procedure LineWithoutFinding_IsRefused(pApply: Boolean);
    /// <summary>A rule that reports nothing in the file is refused and says so.</summary>
    [Test] procedure RuleWithoutFinding_IsRefused;
    /// <summary>Positive control: the line of the finding takes the marker, and lint is silent there afterwards.</summary>
    [Test] procedure LineOfTheFinding_TakesTheMarker;
    /// <summary>A rule that is off still counts: allow asks for that rule by name.</summary>
    [Test] procedure RuleThatIsOff_TakesTheMarker;
    /// <summary>A rule only lint-all judges: the marker is written, exit 0, and stderr says that nothing was checked.</summary>
    [Test] procedure RuleOfLintAll_IsSaid;
    /// <summary>A marker that is there keeps being re-hashed, whatever lint says about the line now.</summary>
    [Test] procedure MarkerThatIsThere_IsRehashed;
    /// <summary>The last line of a statement over several lines answers the finding at its first one.</summary>
    [Test] procedure LastLineOfAStatement_TakesTheMarker;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.WorkDir;

const
  AREA = 'v311refact';
  LINE_CODE   = 9;   { the assignment of 47 }
  LINE_EXCEPT = 10;  { except }
  CODE = 'unit Alw;~interface~procedure P(var x: Integer);~implementation~procedure P(var x: Integer);~begin~  x:= 0;~  try~    x:= 47;~  except~  end;~end;~end.~';
  RULE = 'empty-except';
  EXIT_REFUSED = 1;

function AllowArgs(const pFile: string; pLine: Integer; const pRule: string): TArray<string>;
begin
  Result:= ['allow', pFile, '--fix-line', IntToStr(pLine), '--fix-rule', pRule];
end;

procedure TDLV311AllowNoFindingTest.Put(const pText: string);
begin
  TFile.WriteAllText(FFile, pText.Replace('~', #13#10), TEncoding.ASCII);
end;

procedure TDLV311AllowNoFindingTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
  FFile:= TPath.Combine(FWork, 'Alw.pas');
  Put(CODE);
end;

procedure TDLV311AllowNoFindingTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV311AllowNoFindingTest.LineWithoutFinding_IsRefused(pApply: Boolean);
begin
  var Args: TArray<string>:= AllowArgs(FFile, LINE_CODE, RULE);
  if pApply then Args:= Args + ['--apply'];
  var Before: string:= TFile.ReadAllText(FFile);
  var Run: TDLRunResult:= TDLEngine.Run(Args, FWork);
  Assert.AreEqual(EXIT_REFUSED, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdOut, 'Refusing to write');
  Assert.Contains(Run.StdOut, 'at line ' + IntToStr(LINE_EXCEPT));
  Assert.AreEqual(Before, TFile.ReadAllText(FFile));
end;

procedure TDLV311AllowNoFindingTest.RuleWithoutFinding_IsRefused;
begin
  var Run: TDLRunResult:= TDLEngine.Run(AllowArgs(FFile, LINE_CODE, 'with-statement') + ['--apply'], FWork);
  Assert.AreEqual(EXIT_REFUSED, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdOut, 'none in this file');
end;

procedure TDLV311AllowNoFindingTest.LineOfTheFinding_TakesTheMarker;
begin
  var Run: TDLRunResult:= TDLEngine.Run(AllowArgs(FFile, LINE_EXCEPT, RULE) + ['--apply'], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.Contains(TFile.ReadAllText(FFile), 'dl:ok ' + RULE + '@');
  Run:= TDLEngine.Run(['lint', FFile, '--rule', RULE], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
end;

procedure TDLV311AllowNoFindingTest.RuleThatIsOff_TakesTheMarker;
begin
  var Run: TDLRunResult:= TDLEngine.Run(AllowArgs(FFile, LINE_CODE, 'magic-literal') + ['--apply'], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.Contains(TFile.ReadAllText(FFile), 'dl:ok magic-literal@');
end;

procedure TDLV311AllowNoFindingTest.RuleOfLintAll_IsSaid;
begin
  var Run: TDLRunResult:= TDLEngine.Run(AllowArgs(FFile, LINE_CODE, 'unused-public-symbol') + ['--apply'], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdErr, 'not checked whether "unused-public-symbol" is reported');
  Assert.Contains(TFile.ReadAllText(FFile), 'dl:ok unused-public-symbol@');
end;

procedure TDLV311AllowNoFindingTest.MarkerThatIsThere_IsRehashed;
begin
  Put(CODE.Replace('x:= 47;', 'x:= 47;  // dl:ok ' + RULE + '@0123 -- read'));
  var Run: TDLRunResult:= TDLEngine.Run(AllowArgs(FFile, LINE_CODE, RULE) + ['--apply'], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.DoesNotContain(TFile.ReadAllText(FFile), '@0123');
end;

procedure TDLV311AllowNoFindingTest.LastLineOfAStatement_TakesTheMarker;
const
  LONG_CODE = 'unit Alw;~interface~function P(const S: string): string;~implementation~function P(const S: string): string;~var I: Integer;~begin~  Result:= '''';~' +
    '  for I:= 1 to Length(S) do~    Result:= Result +~      S;~end;~end.~';
  RULE_CONCAT = 'concat-in-loop';
  LINE_LAST = 11;
begin
  Put(LONG_CODE);
  var Run: TDLRunResult:= TDLEngine.Run(AllowArgs(FFile, LINE_LAST, RULE_CONCAT) + ['--apply'], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Run:= TDLEngine.Run(['lint', FFile, '--rule', RULE_CONCAT], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV311AllowNoFindingTest);

end.
