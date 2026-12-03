unit DLT.Fix.RiskyTag;

/// <summary>A risky fix is tagged risky:true in the JSON preview and "[risky" in the text dry run; a safe one is
/// risky:false.</summary>
/// <remarks>Twin of tests\autofix\run_fix_risky_tag.ps1 (5 checks -> 5 tests, same expectations). Category fix.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Fix.Common;

type
  /// <summary>run_fix_risky_tag.ps1 twin.</summary>
  [TestFixture]
  [Category('fix')]
  TDLFixRiskyTagTest = class
  strict private
    FWork: string;
    FRisky: TFixRows;
    FSafe: TFixRows;
    FText: string;
  public
    /// <summary>Runs the three previews once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>off-by-one-count finding present.</summary>
    [Test] procedure RiskyFindingPresent;
    /// <summary>off-by-one-count fixable=true.</summary>
    [Test] procedure RiskyFixable;
    /// <summary>off-by-one-count risky=true.</summary>
    [Test] procedure RiskyFlag;
    /// <summary>redundant-not-not risky=false.</summary>
    [Test] procedure SafeNotRisky;
    /// <summary>text dry-run notes [risky.</summary>
    [Test] procedure TextDryRunNotesRisky;
  end;

implementation

uses
  System.SysUtils,
  DLT.Engine,
  DLT.WorkDir,
  DLT.FX;

procedure TDLFixRiskyTagTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('fixrisky');
  var Risky: string:= TDLWorkDir.CopyInto(TFX.Fixture('tests\autofix\fixtures\off_by_one.pas'), FWork);
  FRisky:= TFix.Rows(TDLEngine.Run(['lint', '--file', Risky, '--fix', '--fix-line', '14', '--fix-rule', 'off-by-one-count',
    '--json'], FWork).StdOut);
  var Safe: string:= TDLWorkDir.CopyInto(TFX.Fixture('tests\autofix\fixtures\redundant_not_not.pas'), FWork);
  FSafe:= TFix.Rows(TDLEngine.Run(['lint', '--file', Safe, '--fix', '--fix-line', '12', '--fix-rule', 'redundant-not-not',
    '--json'], FWork).StdOut);
  FText:= TDLEngine.Run(['lint', '--file', Risky, '--fix', '--fix-line', '14', '--fix-rule', 'off-by-one-count'],
    FWork).StdOut;
end;

procedure TDLFixRiskyTagTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLFixRiskyTagTest.RiskyFindingPresent;
begin
  Assert.IsTrue(FRisky.CountOf('off-by-one-count') > 0, 'finding present: ' + FRisky.Summary);
end;

procedure TDLFixRiskyTagTest.RiskyFixable;
var
  Row: TFixRow;
begin
  Assert.IsTrue(FRisky.First('off-by-one-count', Row) and (Row.Fixable = ftTrue), 'fixable=true');
end;

procedure TDLFixRiskyTagTest.RiskyFlag;
var
  Row: TFixRow;
begin
  Assert.IsTrue(FRisky.First('off-by-one-count', Row) and (Row.Risky = ftTrue), 'risky=true');
end;

procedure TDLFixRiskyTagTest.SafeNotRisky;
var
  Row: TFixRow;
begin
  Assert.IsTrue(FSafe.First('redundant-not-not', Row) and (Row.Risky = ftFalse), 'risky=false');
end;

procedure TDLFixRiskyTagTest.TextDryRunNotesRisky;
begin
  Assert.IsTrue(FText.Contains('[risky'), 'text dry run: ' + FText);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLFixRiskyTagTest);

end.
