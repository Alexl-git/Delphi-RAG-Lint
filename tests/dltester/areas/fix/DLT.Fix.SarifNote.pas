unit DLT.Fix.SarifNote;

/// <summary>`lint --fix --format sarif` falls back to text and says so on stderr.</summary>
/// <remarks>Twin of tests\autofix\run_fix_sarif_note.ps1 (2 checks -> 2 tests, same expectations; in-process, the
/// old runner redirected the same two streams of a spawned process). Category fix.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_fix_sarif_note.ps1 twin.</summary>
  [TestFixture]
  [Category('fix')]
  TDLFixSarifNoteTest = class
  strict private
    FWork: string;
    FErr: string;
    FOut: string;
  public
    /// <summary>Runs the fix with --format sarif once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>stderr mentions the SARIF-not-supported note.</summary>
    [Test] procedure StderrNotesSarif;
    /// <summary>stdout is NOT sarif json ($schema absent).</summary>
    [Test] procedure StdoutNotSarif;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir,
  DLT.FX;

procedure TDLFixSarifNoteTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('fixsarif');
  var Target: string:= TDLWorkDir.CopyInto(TFX.Fixture('tests\autofix\fixtures\redundant_not_not.pas'), FWork);
  var R: TDLRunResult:= TDLEngine.Run(['lint', '--file', Target, '--fix', '--format', 'sarif'], FWork);
  FErr:= R.StdErr;
  FOut:= R.StdOut;
end;

procedure TDLFixSarifNoteTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLFixSarifNoteTest.StderrNotesSarif;
begin
  Assert.IsTrue(TRegEx.IsMatch(FErr, 'sarif', [roIgnoreCase]) and TRegEx.IsMatch(FErr, 'text', [roIgnoreCase]),
    'stderr: ' + FErr);
end;

procedure TDLFixSarifNoteTest.StdoutNotSarif;
begin
  Assert.IsTrue(FOut <> '', 'positive control: the run produced stdout');
  Assert.IsFalse(FOut.Contains('$schema'), 'stdout must not be SARIF json');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLFixSarifNoteTest);

end.
