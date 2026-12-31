unit DLT.SelfTest.Harness;

/// <summary>Pins the harness contract itself: an in-process verb run returns the exit
/// code, stdout and stderr the CLI process would, ParamStr is redirected only for the
/// call, runs are isolated, and the process route captures and kills.</summary>
/// <remarks>Replaces no PowerShell runner (harness self-test). Category selftest.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Route W (DLT.Engine) and process route (DLT.Process) self-tests.</summary>
  [TestFixture]
  [Category('selftest')]
  TDLHarnessSelfTest = class
  public
    /// <summary>`--version` in-process: exit 0, stdout names DRAGLINT_VERSION.</summary>
    [Test] procedure VersionRunsInProcess;
    /// <summary>An unknown verb: exit 2 and the error on stderr, not stdout (positive control
    /// for the stream split).</summary>
    [Test] procedure UnknownVerbExits2OnStderr;
    /// <summary>ParamStr is the tester's own again after a Run; ExitCode untouched.</summary>
    [Test] procedure ParamStrRestoredAfterRun;
    /// <summary>A second run's stdout does not carry the first run's text (--json keeps the help text,
    /// which names the version, out of the second run).</summary>
    [Test] procedure RunsAreIsolated;
    /// <summary>An argument with a space reaches the CLI as ONE argument.</summary>
    [Test] procedure ArgumentWithSpaceStaysOne;
    /// <summary>Arguments ParamStr cannot carry are refused up front.</summary>
    [Test] procedure UncarriableArgumentRefused;
    /// <summary>Process route: exit code and both streams of a child.</summary>
    [Test] procedure ProcessCapturesExitAndStreams;
    /// <summary>Process route: a child past its timeout is killed with its tree.</summary>
    [Test] procedure ProcessTimeoutKills;
    /// <summary>Process route: a job closed during the run ends a healthy child with exit code 0 and without output; that is no clean result.</summary>
    [Test] procedure ProcessLostJobIsNoCleanEnd;
    /// <summary>Closes the one job of this process that ends its programs when it is closed; what a stray CloseHandle of other code would do.</summary>
    class procedure CloseTheJob; static;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  DRagLint.Core.Model,
  DLT.Engine,
  DLT.Process,
  DLT.WorkDir;

const
  EXIT_USAGE = 2;
  CHILD_EXIT = 7;
  SHORT_TIMEOUT_MS = 1500;
  LONG_CHILD_S = 20;
  LONG_CHILD_MS = LONG_CHILD_S * 1000;

procedure TDLHarnessSelfTest.VersionRunsInProcess;
begin
  var R: TDLRunResult:= TDLEngine.Run(['--version']);
  Assert.AreEqual('', R.Escaped, 'exception escaped the CLI');
  Assert.AreEqual(0, R.ExitCode, 'exit code; stderr=' + R.StdErr);
  Assert.Contains(R.StdOut, 'drag-lint ' + DRAGLINT_VERSION, 'stdout');
end;

procedure TDLHarnessSelfTest.UnknownVerbExits2OnStderr;
begin
  var R: TDLRunResult:= TDLEngine.Run(['no-such-verb-dltester']);
  Assert.AreEqual(EXIT_USAGE, R.ExitCode, 'exit code');
  Assert.Contains(R.StdErr, 'unknown command: no-such-verb-dltester', 'stderr');
  Assert.DoesNotContain(R.StdOut, 'ERROR: unknown command', 'the error must not reach stdout');
end;

procedure TDLHarnessSelfTest.ParamStrRestoredAfterRun;
begin
  var Before: Integer:= ParamCount;
  var Arg1: string:= ParamStr(1);
  System.ExitCode:= 0;
  TDLEngine.Run(['no-such-verb-dltester', 'x', 'y', 'z']);
  Assert.IsTrue(TDLEngine.ArgsHookInstalled, 'GetCommandLineW slot patched');
  Assert.AreEqual(Before, ParamCount, 'ParamCount after the run');
  Assert.AreEqual(Arg1, ParamStr(1), 'ParamStr(1) after the run');
  Assert.AreEqual(0, System.ExitCode, 'System.ExitCode after a failing run');
end;

procedure TDLHarnessSelfTest.RunsAreIsolated;
begin
  var First: TDLRunResult:= TDLEngine.Run(['--version']);
  var Second: TDLRunResult:= TDLEngine.Run(['no-such-verb-dltester', '--json']);
  Assert.Contains(First.StdOut, 'drag-lint ', 'first stdout (positive control)');
  Assert.DoesNotContain(Second.StdOut, 'drag-lint ' + DRAGLINT_VERSION, 'second stdout carries the first run');
end;

procedure TDLHarnessSelfTest.ArgumentWithSpaceStaysOne;
begin
  var Dir: string:= TDLWorkDir.New('with space');
  try
    var Pas: string:= TPath.Combine(Dir, 'Tiny.pas');
    TDLWorkDir.WriteAsciiCrlf(Pas, 'unit Tiny;'#10#10'interface'#10#10'/// <summary>Two.</summary>'#10'function Two: Integer;'#10#10 +
      'implementation'#10#10'function Two: Integer;'#10'begin'#10'  Result:= 2;'#10'end;'#10#10'end.'#10);
    var R: TDLRunResult:= TDLEngine.Run(['lint', Pas, '--json'], Dir);
    Assert.AreEqual(0, R.ExitCode, 'lint of a clean unit under a path with a space; stderr=' + R.StdErr);
    Assert.StartsWith('[', R.StdOut.Trim, 'a JSON array on stdout');
  finally
    TDLWorkDir.Drop(Dir);
  end;
end;

procedure TDLHarnessSelfTest.UncarriableArgumentRefused;
begin
  Assert.WillRaise(procedure begin TDLEngine.CommandLineFor(['a"b']); end, EArgumentException, 'quote');
  Assert.WillRaise(procedure begin TDLEngine.CommandLineFor(['']); end, EArgumentException, 'empty');
  Assert.AreEqual('"' + ParamStr(0) + '" lint "a b" c', TDLEngine.CommandLineFor(['lint', 'a b', 'c']), 'quoting');
end;

procedure TDLHarnessSelfTest.ProcessCapturesExitAndStreams;
begin
  var R: TDLProcResult:= TDLProcess.Run('cmd.exe', ['/c', 'echo out-text & echo err-text 1>&2 & exit ' + IntToStr(CHILD_EXIT)]);
  Assert.IsFalse(R.TimedOut, 'timed out');
  Assert.AreEqual(CHILD_EXIT, R.ExitCode, 'exit code');
  Assert.Contains(R.StdOut, 'out-text', 'stdout');
  Assert.Contains(R.StdErr, 'err-text', 'stderr');
  Assert.DoesNotContain(R.StdOut, 'err-text', 'stderr kept apart');
end;

procedure TDLHarnessSelfTest.ProcessTimeoutKills;
begin
  var R: TDLProcResult:= TDLProcess.Run('cmd.exe', ['/c', 'ping -n ' + IntToStr(LONG_CHILD_S) + ' 127.0.0.1 >NUL'], '', SHORT_TIMEOUT_MS);
  Assert.IsTrue(R.TimedOut, 'timeout flag');
  Assert.AreEqual(-1, R.ExitCode, 'exit code of a killed child');
  Assert.IsTrue(R.ElapsedMs < LONG_CHILD_MS div 2, Format('killed early (%d ms)', [R.ElapsedMs]));
end;

class procedure TDLHarnessSelfTest.CloseTheJob;
const
  HANDLE_STEP = 4;
  LAST_HANDLE = $4000;
  LOOKS = 100;
  LOOK_MS = 20;
var
  Limit: TJobObjectExtendedLimitInformation;
begin
  for var Look: Integer:= 1 to LOOKS do
  begin
    for var I: Integer:= 1 to LAST_HANDLE div HANDLE_STEP do
      if QueryInformationJobObject(THandle(I * HANDLE_STEP), JobObjectExtendedLimitInformation, @Limit, SizeOf(Limit), nil) and
        (Limit.BasicLimitInformation.LimitFlags and JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE <> 0) then
      begin
        Sleep(LOOK_MS * HANDLE_STEP); { the child is in the job and works }
        CloseHandle(THandle(I * HANDLE_STEP));
        Exit;
      end;
    Sleep(LOOK_MS);
  end;
end;

procedure TDLHarnessSelfTest.ProcessLostJobIsNoCleanEnd;
const
  HEALTHY: array[0..1] of string = ('/c', 'ping -n 3 127.0.0.1 >NUL & echo []');
begin
  Assert.AreEqual('[]', TDLProcess.Run('cmd.exe', HEALTHY).StdOut.Trim, 'control: the child is healthy');
  var Closer: TThread:= TThread.CreateAnonymousThread(CloseTheJob);
  Closer.FreeOnTerminate:= False;
  Closer.Start;
  try
    try
      var R: TDLProcResult:= TDLProcess.Run('cmd.exe', HEALTHY);
      Assert.Fail(Format('taken for a result: exit code %d, %d characters of output, %d ms', [R.ExitCode, Length(R.StdOut), R.ElapsedMs]));
    except
      on E: EDLLostChild do Assert.Contains(E.Message, 'was closed during the run');
    end;
  finally
    Closer.WaitFor;
    Closer.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLHarnessSelfTest);

end.
