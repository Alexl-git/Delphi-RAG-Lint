unit DLT.T2a4.CliExitUnknown;

/// <summary>The documented exit codes for a mistyped command line: an unknown VERB exits 2 with `unknown command:`,
/// an unknown FLAG exits 3 and is named on stderr; `--version` exits 0 (positive control).</summary>
/// <remarks>Twin of tests\autotest\run_cli_exit_unknown.ps1 (3 checks -> 3 tests, same expectations). Category t2a4.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_cli_exit_unknown.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a4')]
  TDLT2a4CliExitUnknownTest = class
  public
    /// <summary>CONTROL: --version exits 0.</summary>
    [Test] procedure VersionExitsZero;
    /// <summary>An unknown verb exits 2 with "unknown command".</summary>
    [Test] procedure UnknownVerbExitsTwo;
    /// <summary>An unknown flag exits 3 and is named on stderr, without FATAL.</summary>
    [Test] procedure UnknownFlagExitsThree;
  end;

implementation

uses
  System.RegularExpressions,
  DLT.Engine;

const
  EXIT_USAGE = 2;
  EXIT_FATAL = 3;

procedure TDLT2a4CliExitUnknownTest.VersionExitsZero;
begin
  Assert.AreEqual(0, TDLEngine.Run(['--version']).ExitCode, 'exit code');
end;

procedure TDLT2a4CliExitUnknownTest.UnknownVerbExitsTwo;
begin
  var R: TDLRunResult:= TDLEngine.Run(['nosuchverb-w5']);
  Assert.IsTrue((R.ExitCode = EXIT_USAGE) and (R.StdOut + R.StdErr).Contains('unknown command: nosuchverb-w5'), 'exit ' + R.ExitCode.ToString + ': ' + R.StdOut + R.StdErr);
end;

procedure TDLT2a4CliExitUnknownTest.UnknownFlagExitsThree;
begin
  var R: TDLRunResult:= TDLEngine.Run(['cycles', '--no-such-flag-w5']);
  Assert.IsTrue((R.ExitCode = EXIT_FATAL) and R.StdErr.Contains('unknown option --no-such-flag-w5 for ') and not R.StdErr.Contains('FATAL'), 'exit ' + R.ExitCode.ToString + ': ' + R.StdOut + R.StdErr);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a4CliExitUnknownTest);

end.
