unit DLT.SelfTest.CrashGuard;

/// <summary>Pins TDLCrashGuard (FATALGUARD25): a lint / lint-all / query run whose engine crashed (stderr
/// 'FATAL:', or --json output that is not JSON) FAILS the running test instead of reading as "no findings".</summary>
/// <remarks>Lesson TAINTGUARD26: an engine that died in lint-all (FATAL, exit 3, 0 findings) made every
/// "finding must be ABSENT" check pass vacuously. The stub engine here is a copy of cmd.exe named
/// drag-lint-stub.exe that prints FATAL on stderr and exits 3, so the guard runs on the real TDLProcess path.
/// Category selftest.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The crash guard's verdicts, pure and through a spawned stub engine.</summary>
  [TestFixture]
  [Category('selftest')]
  TDLCrashGuardCases = class
  public
    /// <summary>CrashReason flags FATAL stderr and non-JSON --json output, and nothing healthy (positive controls included).</summary>
    [Test] procedure ReasonClassifiesRuns;
    /// <summary>With --output FILE the file is judged, not the empty stdout: JSON in it is healthy; a missing, empty or non-JSON file is a crash.</summary>
    [Test] procedure OutputFileIsJudged;
    /// <summary>A --fix run without --output prints its JSON to stdout: that is judged, and an empty one is a crash. With --output the file is.</summary>
    [Test] procedure FixRunIsJudgedOnStdOut;
    /// <summary>--help wins over --json: help text is healthy, a FATAL beside it is still a crash.</summary>
    [Test] procedure HelpTextIsNotACrash;
    /// <summary>A stub engine printing FATAL and exiting 3 fails an absence check; pAllowCrash opts out; a healthy stub passes.</summary>
    [Test] procedure StubCrashFailsTheTest;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DUnitX.Exceptions,
  DLT.Process,
  DLT.WorkDir;

procedure TDLCrashGuardCases.ReasonClassifiesRuns;
begin
  Assert.AreNotEqual('', TDLCrashGuard.CrashReason(['lint-all', '--json'], 3, '', 'FATAL: ERegularExpressionError: bad'), 'FATAL on lint-all');
  Assert.AreNotEqual('', TDLCrashGuard.CrashReason(['lint', 'x.pas'], 3, '', 'note'#13#10'FATAL: EAccessViolation'), 'FATAL on a later stderr line');
  Assert.AreNotEqual('', TDLCrashGuard.CrashReason(['query', '--json'], 0, 'oops not json', ''), 'non-JSON --json output');
  Assert.AreNotEqual('', TDLCrashGuard.CrashReason(['lint', '--json'], 0, '', ''), 'empty --json output');
  { positive controls: the guard must not fire on healthy or out-of-scope runs }
  Assert.AreEqual('', TDLCrashGuard.CrashReason(['lint', '--json'], 1, '[]', ''), 'empty finding array is healthy');
  Assert.AreEqual('', TDLCrashGuard.CrashReason(['lint', '--json'], 1, '[{"rule":"x"}]', ''), 'findings are healthy');
  Assert.AreEqual('', TDLCrashGuard.CrashReason(['lint', '--bogus'], 3, '', 'FATAL: Unknown argument: --bogus'), 'usage error is not a crash');
  Assert.AreEqual('', TDLCrashGuard.CrashReason(['lint', '--bogus'], 3, '', 'FATAL: EArgumentException: Unknown argument: --bogus'), 'usage error as the engine prints it');
  Assert.AreEqual('', TDLCrashGuard.CrashReason(['lint', '--shared-db', 'x'], 3, '', 'FATAL: Exception: Unknown argument: --shared-db (lint-all only)'), 'option of another verb');
  Assert.AreNotEqual('', TDLCrashGuard.CrashReason(['lint', 'x.pas'], 3, '', 'FATAL: EAccessViolation: read of Unknown argument'), 'a crash that only mentions the words');
  Assert.AreEqual('', TDLCrashGuard.CrashReason(['index', 'x'], 3, '', 'FATAL: EFoo'), 'verb outside lint/lint-all/query');
  Assert.AreEqual('', TDLCrashGuard.CrashReason(['lint', 'x.pas'], 0, 'text report', ''), 'text mode is not JSON-checked');
end;

procedure TDLCrashGuardCases.OutputFileIsJudged;
begin
  var Dir: string:= TPath.Combine(TDLWorkDir.Root, 'crashguard-' + TDLWorkDir.UniqueTag);
  TDirectory.CreateDirectory(Dir);
  try
    var Args: TArray<string>:= ['lint-all', '--json', '--output', 'out.json'];
    Assert.AreNotEqual('', TDLCrashGuard.CrashReason(Args, 1, '', '', Dir), 'no file written');
    TFile.WriteAllText(TPath.Combine(Dir, 'out.json'), '');
    Assert.AreNotEqual('', TDLCrashGuard.CrashReason(Args, 1, '', '', Dir), 'empty file');
    TFile.WriteAllText(TPath.Combine(Dir, 'out.json'), 'half a rep');
    Assert.AreNotEqual('', TDLCrashGuard.CrashReason(Args, 1, '', '', Dir), 'non-JSON file');
    TFile.WriteAllText(TPath.Combine(Dir, 'out.json'), '[]');
    Assert.AreEqual('', TDLCrashGuard.CrashReason(Args, 1, '', '', Dir), 'JSON in the file is healthy');
  finally
    TDirectory.Delete(Dir, True);
  end;
end;

procedure TDLCrashGuardCases.FixRunIsJudgedOnStdOut;
begin
  var Args: TArray<string>:= ['lint-all', '--fix', '--json'];
  Assert.AreEqual('', TDLCrashGuard.CrashReason(Args, 0, '[]', '', TDLWorkDir.Root), 'JSON on stdout is healthy');
  Assert.AreNotEqual('', TDLCrashGuard.CrashReason(Args + ['--output', 'never-written.txt'], 0, '[]', '', TDLWorkDir.Root), 'with --output the file counts (2.8)');
  Assert.AreNotEqual('', TDLCrashGuard.CrashReason(Args, 0, '', '', TDLWorkDir.Root), 'empty stdout is a crash');
  Assert.AreNotEqual('', TDLCrashGuard.CrashReason(Args, 0, 'half a rep', '', TDLWorkDir.Root), 'non-JSON stdout is a crash');
end;

procedure TDLCrashGuardCases.HelpTextIsNotACrash;
begin
  var Args: TArray<string>:= ['lint', '--json', '--help'];
  Assert.AreEqual('', TDLCrashGuard.CrashReason(Args, 0, 'drag-lint - usage', '', TDLWorkDir.Root), 'help text is healthy');
  Assert.AreNotEqual('', TDLCrashGuard.CrashReason(Args, 3, '', 'FATAL: EAccessViolation', TDLWorkDir.Root), 'a FATAL is a crash with --help too');
  Assert.AreNotEqual('', TDLCrashGuard.CrashReason(['lint', '--json'], 0, 'drag-lint - usage', '', TDLWorkDir.Root), 'control: the same text without --help');
end;

procedure TDLCrashGuardCases.StubCrashFailsTheTest;
begin
  var Dir: string:= TPath.Combine(TDLWorkDir.Root, 'crashguard-' + TDLWorkDir.UniqueTag);
  TDirectory.CreateDirectory(Dir);
  try
    var Stub: string:= TPath.Combine(Dir, 'drag-lint-stub.exe');
    TFile.Copy(TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\cmd.exe'), Stub);
    { cmd runs: /c lint & echo FATAL: ERegularExpressionError 1>&2 & exit 3 }
    var Crash: TArray<string>:= ['/c', 'lint', '&', 'echo', 'FATAL:', 'ERegularExpressionError', '1>&2', '&', 'exit', '3'];
    { the vacuous-absence scenario: without the guard this "no finding" check would pass }
    Assert.WillRaise(
      procedure
      begin
        var R: TDLProcResult:= TDLProcess.Run(Stub, Crash, Dir, 60000);
        Assert.AreEqual(0, Pos('rule-x', R.StdOut), 'finding rule-x must be ABSENT');
      end, ETestFailure, 'the crashed stub must fail the test');
    { opt-in: a test whose subject is the crash sees the raw result }
    var Raw: TDLProcResult:= TDLProcess.Run(Stub, Crash, Dir, 60000, True);
    Assert.AreEqual(3, Raw.ExitCode, 'allowed crash: exit 3 comes back');
    Assert.IsTrue(Raw.StdErr.Contains('FATAL:'), 'allowed crash: stderr comes back');
    { positive control: a healthy stub run passes the guard }
    var Ok: TDLProcResult:= TDLProcess.Run(Stub, ['/c', 'lint', '&', 'echo', '[]', '&', 'exit', '0'], Dir, 60000);
    Assert.AreEqual(0, Ok.ExitCode, 'healthy stub exit 0');
  finally
    TDirectory.Delete(Dir, True);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrashGuardCases);

end.
