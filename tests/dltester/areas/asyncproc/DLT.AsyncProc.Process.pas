unit DLT.AsyncProc.Process;

/// <summary>Unit tests of TDLAsyncProcess (DLT.Process): start without waiting, poll, wait with a timeout, read the output while the child runs, no stall on a chatty child, kill the whole tree on timeout and on Destroy.</summary>
/// <remarks>The children are cmd.exe lines with ping as the sleep. "Late" markers are files a grandchild writes after a delay: a file that never appears proves the tree was killed, not only its first process. Category asyncproc.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TDLAsyncProcess tests.</summary>
  [TestFixture]
  [Category('asyncproc')]
  TDLAsyncProcessTest = class
  public
    /// <summary>Start returns while the child still runs; WaitFor reports its end and exit code 0.</summary>
    [Test] procedure T1StartDoesNotBlockAndWaitForEnds;
    /// <summary>A non-zero exit code of the child is reported.</summary>
    [Test] procedure T2ExitCodeIsReported;
    /// <summary>The output written so far can be read while the child still runs.</summary>
    [Test] procedure T3OutputReadableWhileRunning;
    /// <summary>A child writing far more than a pipe buffer holds ends in time and all its output is kept.</summary>
    [Test] procedure T4ChattyChildDoesNotStall;
    /// <summary>WaitOrKill kills a child that outlives the limit: False, TimedOut, exit code -1.</summary>
    [Test] procedure T5WaitOrKillKillsOnTimeout;
    /// <summary>Kill terminates the descendants too: a grandchild's late marker never appears.</summary>
    [Test] procedure T6KillTakesTheTree;
    /// <summary>Freeing the object kills a child that still runs, descendants included.</summary>
    [Test] procedure T7DestroyKillsTheTree;
    /// <summary>A missing executable raises EOSError at Start.</summary>
    [Test] procedure T8MissingExeRaises;
    /// <summary>WaitFor with a short limit returns False and leaves the child running.</summary>
    [Test] procedure T9WaitForTimeoutLeavesChildRunning;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.WorkDir;

const
  SLOW = 'ping -n 4 127.0.0.1 > nul';  { about 3 s }
  FOREVER = 'ping -n 120 127.0.0.1 > nul';
  LATE_WAIT_MS = 6000;  { longer than SLOW }
  SHORT_MS = 400;
  LONG_MS = 60000;
  POLL_MS = 50;
  EXIT_CODE = 7;

function LateLine(const pMarker: string): string;
begin
  Result:= '(' + SLOW + ' & echo late> "' + pMarker + '") | ' + FOREVER;
end;

procedure TDLAsyncProcessTest.T1StartDoesNotBlockAndWaitForEnds;
begin
  var P: TDLAsyncProcess:= TDLAsyncProcess.Start('cmd.exe', ['/c', SLOW]);
  try
    Assert.IsTrue(P.Running, 'running right after Start');
    Assert.IsTrue(P.WaitFor(LONG_MS), 'ends in time');
    Assert.IsFalse(P.Running);
    Assert.AreEqual(0, P.ExitCode);
    Assert.IsFalse(P.TimedOut);
  finally
    P.Free;
  end;
end;

procedure TDLAsyncProcessTest.T2ExitCodeIsReported;
begin
  var P: TDLAsyncProcess:= TDLAsyncProcess.Start('cmd.exe', ['/c', 'exit ' + IntToStr(EXIT_CODE)]);
  try
    Assert.IsTrue(P.WaitFor(LONG_MS));
    Assert.AreEqual(EXIT_CODE, P.ExitCode);
  finally
    P.Free;
  end;
end;

procedure TDLAsyncProcessTest.T3OutputReadableWhileRunning;
begin
  var P: TDLAsyncProcess:= TDLAsyncProcess.Start('cmd.exe', ['/c', 'echo first& ' + SLOW + ' & echo last']);
  try
    var Seen: Boolean:= False;
    var Waited: Integer:= 0;
    while (not Seen) and (Waited < LONG_MS) do
    begin
      Seen:= P.StdOutSoFar.Contains('first');
      if not Seen then Sleep(POLL_MS);
      Inc(Waited, POLL_MS);
    end;
    Assert.IsTrue(Seen, 'first line readable');
    Assert.IsTrue(P.Running, 'still running while its output is read');
    Assert.IsFalse(P.StdOutSoFar.Contains('last'), 'last line not yet written');
    Assert.IsTrue(P.WaitFor(LONG_MS));
    Assert.IsTrue(P.StdOutSoFar.Contains('last'));
  finally
    P.Free;
  end;
end;

procedure TDLAsyncProcessTest.T4ChattyChildDoesNotStall;
begin
  var P: TDLAsyncProcess:= TDLAsyncProcess.Start('cmd.exe', ['/c', 'for /L %i in (1,1,30000) do @echo line%i']);
  try
    Assert.IsTrue(P.WaitFor(LONG_MS), 'a chatty child ends: no pipe to fill');
    Assert.IsTrue(P.StdOutSoFar.Contains('line30000'), 'last line kept');
    Assert.AreEqual(0, P.ExitCode);
  finally
    P.Free;
  end;
end;

procedure TDLAsyncProcessTest.T5WaitOrKillKillsOnTimeout;
begin
  var P: TDLAsyncProcess:= TDLAsyncProcess.Start('cmd.exe', ['/c', FOREVER]);
  try
    Assert.IsFalse(P.WaitOrKill(SHORT_MS), 'killed, did not end by itself');
    Assert.IsTrue(P.TimedOut);
    Assert.IsFalse(P.Running);
    Assert.AreEqual(-1, P.ExitCode);
    Assert.IsTrue(P.Outcome.TimedOut);
  finally
    P.Free;
  end;
end;

procedure TDLAsyncProcessTest.T6KillTakesTheTree;
begin
  var Dir: string:= TDLWorkDir.New('asyncproc6');
  try
    var Marker: string:= TPath.Combine(Dir, 'late.txt');
    var P: TDLAsyncProcess:= TDLAsyncProcess.Start('cmd.exe', ['/c', LateLine(Marker)]);
    try
      Sleep(SHORT_MS);
      P.Kill;
      Assert.IsFalse(P.Running);
      Sleep(LATE_WAIT_MS);
      Assert.IsFalse(TFile.Exists(Marker), 'the grandchild died with its parent');
    finally
      P.Free;
    end;
  finally
    TDLWorkDir.Drop(Dir);
  end;
end;

procedure TDLAsyncProcessTest.T7DestroyKillsTheTree;
begin
  var Dir: string:= TDLWorkDir.New('asyncproc7');
  try
    var Marker: string:= TPath.Combine(Dir, 'late.txt');
    var P: TDLAsyncProcess:= TDLAsyncProcess.Start('cmd.exe', ['/c', LateLine(Marker)]);
    Sleep(SHORT_MS);
    P.Free;
    Sleep(LATE_WAIT_MS);
    Assert.IsFalse(TFile.Exists(Marker), 'Destroy killed the tree');
  finally
    TDLWorkDir.Drop(Dir);
  end;
end;

procedure TDLAsyncProcessTest.T8MissingExeRaises;
begin
  Assert.WillRaise(
    procedure
    begin
      TDLAsyncProcess.Start('no-such-exe-asyncproc.exe', []).Free;
    end, EOSError);
end;

procedure TDLAsyncProcessTest.T9WaitForTimeoutLeavesChildRunning;
begin
  var P: TDLAsyncProcess:= TDLAsyncProcess.Start('cmd.exe', ['/c', SLOW]);
  try
    Assert.IsFalse(P.WaitFor(SHORT_MS), 'short wait runs out');
    Assert.IsTrue(P.Running, 'the child lives on');
    Assert.IsFalse(P.TimedOut, 'WaitFor does not kill');
    Assert.IsTrue(P.WaitFor(LONG_MS));
  finally
    P.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLAsyncProcessTest);

end.