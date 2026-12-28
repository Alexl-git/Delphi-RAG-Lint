unit DLT.T5cs3.ProcrunTimeout;

/// <summary>Twin of tests\plugin\run_procrun_timeout.ps1 (ProcRunTimeoutTests.dpr, linked in-process over src\delphi-plugin\DragLint.Plugin.ProcRun.pas): the plugin job timeout is a STALL budget enforced while the child runs, and a timeout kills the whole child tree.</summary>
/// <remarks>24 tests = the program's 24 checks (1a-b, 2a-c, 3a-f, 4a-c, 5a-e, 6a-c, 7a-b). The 8 MB throughput file is written in a DLT.Temp folder instead of %TEMP%. Category t5cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_procrun_timeout.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs3')]
  TDLT5cs3ProcrunTimeoutTest = class
  strict private
    FRec: TS3Rec;
  public
    /// <summary>Runs the ported program once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the program.</summary>
    /// <param name="pId">Check id (C01 ...).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T5cs3ProcrunTimeoutCheck(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Diagnostics,
  Winapi.Windows,
  Winapi.TlHelp32,
  DragLint.Plugin.ProcRun,
  DLT.Process,
  DLT.Temp,
  DLT.UnderLoad;

const
  CHECKS = 24;
  CExpectedTimedOut = -2;   { PROCRUN_TIMED_OUT_EXIT_CODE }
  CTimeoutMs        = 2000;
  CSlackMs          = 2000;
  CLineCount        = 3000;
  CSleeperPings     = 4;        { ping -n 4: ~3 s, a line about every second }
  CShortTimeoutMs   = 1000;
  CLongTimeoutMs    = 30000;
  CBigBytes         = 8 * 1024 * 1024;
  CBigLineLen       = 100;
  CBigRunMs         = 120000;
  CBigBoundMs       = 8000;     { at 100% CPU: 4 KB pipe 15.4 s, 1 MB pipe 3.4 s }
  CChattyPings      = 5;        { ~4 s of output, a line about every second }
  CBusyExit         = 7;        { the exit code the busy child gives itself }
  CBusySeconds      = 5;        { a silent CPU spin well past the 2 s budget }

var
  GOut   : string ;
  GRc    : Integer;
  GHandle: THandle;
  GPid   : DWORD  ;
  GDone  : Boolean;

procedure Check(const AName: string; ACond: Boolean; const ADetail: string = '');
begin
  S3Check(AName + (if ACond then '' else ' ' + ADetail), ACond);
end;

function SysExe(const AName: string): string;
begin
  Result:= TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\' + AName);
end;

{ First process named AExe whose parent is AParentPid, or 0. By name, because
  cmd.exe's console host (conhost.exe) is also its child. }
function FindChildPid(AParentPid: DWORD; const AExe: string): DWORD;
var
  Snap : THandle;
  Entry: TProcessEntry32W;
begin
  Result:= 0;
  Snap:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snap = INVALID_HANDLE_VALUE then Exit;
  try
    Entry.dwSize:= SizeOf(Entry);
    if Process32FirstW(Snap, Entry) then
      repeat
        if (Entry.th32ParentProcessID = AParentPid) and SameText(string(Entry.szExeFile), AExe) then Exit(Entry.th32ProcessID);
      until not Process32NextW(Snap, Entry);
  finally
    CloseHandle(Snap);
  end;
end;

function CountOf(const ANeedle, AHay: string): Integer;
var
  P: Integer;
begin
  Result:= 0;
  P:= Pos(ANeedle, AHay);
  while P > 0 do
  begin
    Inc(Result);
    P:= Pos(ANeedle, AHay, P + Length(ANeedle));
  end;
end;

procedure TestQuickChild;
var
  Outp: string ;
  Rc  : Integer;
begin
  Rc:= RunCaptureStdout(Format('"%s" /c echo hello-procrun', [SysExe('cmd.exe')]), Outp, 10000);  // dl:ok large-magic-number@67a8, magic-literal@67a8 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('1a quick child exits 0', Rc = 0, Format('rc=%d', [Rc]));
  Check('1b quick child output intact', Pos('hello-procrun', Outp) > 0, 'output=' + Outp);  // dl:ok pos-for-contains@1fdd -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
end;

procedure TestBigOutput;
var
  Outp : string ;
  Rc   : Integer;
  Lines: TStringList;
begin
  Rc:= RunCaptureStdout(Format('"%s" /c for /l %%i in (1,1,%d) do @echo line%%i',
                               [SysExe('cmd.exe'), CLineCount]), Outp, 30000);  // dl:ok large-magic-number@5005, magic-literal@5005 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Lines:= TStringList.Create;
  try
    Lines.Text:= Trim(Outp);
    Check('2a big-output child exits 0', Rc = 0, Format('rc=%d', [Rc]));
    Check('2b every line arrives', Lines.Count = CLineCount, Format('lines=%d', [Lines.Count]));
    Check('2c last line intact',
          (Lines.Count > 0) and (Lines[Lines.Count - 1] = 'line' + IntToStr(CLineCount)),
          'last=' + (if Lines.Count > 0 then Lines[Lines.Count - 1] else ''));
  finally
    Lines.Free;
  end;
end;

procedure TestSilentTree;
var
  Worker  : TThread;
  SW      : TStopwatch;
  GrandPid: DWORD;
  Grand   : THandle;
begin
  GDone:= False;
  GHandle:= 0;
  GPid:= 0;
  GOut:= '';
  GRc:= 0;
  SW:= TStopwatch.StartNew;
  Worker:= TThread.CreateAnonymousThread(
    procedure  // dl:ok exception-escapes-thread@0487 -- REVIEWED 2026-12-07 DTEST5C: test worker ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; an exception in it leaves its done flag unset and the waiting check fails
    begin
      GRc:= RunCaptureStdoutCancellable(
              Format('"%s" /c "%s" -n 12 127.0.0.1 >nul', [SysExe('cmd.exe'), SysExe('ping.exe')]),
              GOut, CTimeoutMs, 0, GHandle, GPid);
      GDone:= True;
    end);
  Worker.FreeOnTerminate:= False;
  Worker.Start;
  try
    { find ping.exe under cmd.exe while the run is live; hold it by handle }
    Grand:= 0;
    GrandPid:= 0;
    while (not GDone) and (Grand = 0) and (SW.ElapsedMilliseconds < CTimeoutMs) do
    begin
      if GPid <> 0 then GrandPid:= FindChildPid(GPid, 'ping.exe');
      if GrandPid <> 0 then Grand:= OpenProcess(SYNCHRONIZE, False, GrandPid);
      if Grand = 0 then Sleep(20);  // dl:ok magic-literal@fe5b -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    end;
    while (not GDone) and (SW.ElapsedMilliseconds < 20000) do Sleep(20);  // dl:ok large-magic-number@c69d, magic-literal@c69d -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    SW.Stop;
    Check('3a silent child returns within timeout + 2 s', GDone and (SW.ElapsedMilliseconds <= CTimeoutMs + CSlackMs),
          Format('elapsed=%d ms done=%s', [SW.ElapsedMilliseconds, BoolToStr(GDone, True)]));
    Check('3b timeout reported distinctly', GRc = CExpectedTimedOut, Format('rc=%d', [GRc]));
    Check('3c output names the timeout', Pos('timed out after 2 s', GOut) > 0, 'output=' + GOut);  // dl:ok pos-for-contains@0f5e -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('3d direct child is gone', (GHandle <> 0) and (WaitForSingleObject(GHandle, 0) = WAIT_OBJECT_0));
    Check('3e grandchild was observed', Grand <> 0, 'no ping.exe under cmd.exe pid ' + IntToStr(GPid));
    Check('3f grandchild (tree) is gone', (Grand <> 0) and (WaitForSingleObject(Grand, 0) = WAIT_OBJECT_0));
    if Grand <> 0 then CloseHandle(Grand);
  finally
    Worker.WaitFor;
    Worker.Free;
    CloseProcessHandle(GHandle);
  end;
end;

{ 4 (owner ruling 2026-11-01, fix/late-results): the budget is a STALL budget,
  not a wall clock. A child that keeps writing (ping prints a line about every
  second) runs PAST the 2 s budget to its own end: exit 0, every reply kept, no
  timeout notice. Before the fix it was killed at 2 s and its result lost. }
procedure TestChattyChild;
var
  Outp: string ;
  Rc  : Integer;
begin
  Rc:= RunCaptureStdout(Format('"%s" -n %d 127.0.0.1', [SysExe('ping.exe'), CChattyPings]), Outp, CTimeoutMs);
  Check('4a chatty child runs past the stall budget to its own exit 0', Rc = 0, Format('rc=%d', [Rc]));
  Check('4b every reply is kept', CountOf('TTL=', Outp) = CChattyPings, 'output=' + Outp);
  Check('4c no timeout notice', Pos('timed out', Outp) = 0, 'output=' + Outp);  // dl:ok pos-for-contains@c86a -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
end;

{ 7 (fix/late-results): a child that writes NOTHING but is busy on the CPU is
  working, not hung -- it too runs past the stall budget to its own end. The child takes the priority of
  the tester; at Idle priority below busy programs it was measured without 5 ms of processor time for
  12 s, and then the plugin cannot see the work. So a red run on a full machine is measured again. }
procedure TestBusySilentChild;
var
  Outp: string ;
  Rc  : Integer;
begin
  Rc:= 0;
  TDLUnderLoad.Measure('C23 a silent child that is busy on the CPU',
    function: string
    begin
      Rc:= RunCaptureStdout(Format('"%s" -NoProfile -NonInteractive -Command "$e=[DateTime]::Now.AddSeconds(%d); while([DateTime]::Now -lt $e){}; exit %d"',
                                   [TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\WindowsPowerShell\v1.0\powershell.exe'), CBusySeconds, CBusyExit]),
                        Outp, CTimeoutMs);
      Result:= if Rc = CBusyExit then '' else Format('rc=%d output=%s', [Rc, Outp]);
    end);
  Check('7a CPU-busy silent child runs past the stall budget to its own exit code', Rc = CBusyExit, Format('rc=%d output=%s', [Rc, Outp]));
  Check('7b no timeout notice', Pos('timed out', Outp) = 0, 'output=' + Outp);  // dl:ok pos-for-contains@0f0c -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
end;

{ 5: ONE SILENT sleeping child (no output, no CPU -- the hung shape) under two
  stall budgets. Under CShortTimeoutMs it is killed and reports the timeout;
  under CLongTimeoutMs the very same command line ends on its own, exit 0, no
  timeout notice. The control is what proves 5a-5c come from the budget and
  not from a child that cannot run here. }
procedure TestSleeperBothWays;
var
  Cmd : string ;
  Outp: string ;
  Rc  : Integer;
  SW  : TStopwatch;
begin
  Cmd:= Format('"%s" /c "%s" -n %d 127.0.0.1 >nul', [SysExe('cmd.exe'), SysExe('ping.exe'), CSleeperPings]);
  SW:= TStopwatch.StartNew;
  Rc:= RunCaptureStdout(Cmd, Outp, CShortTimeoutMs);
  SW.Stop;
  Check('5a silent sleeper past a short stall budget returns within it + 2 s',
        SW.ElapsedMilliseconds <= CShortTimeoutMs + CSlackMs, Format('elapsed=%d ms', [SW.ElapsedMilliseconds]));
  Check('5b sleeper reports the timeout', Rc = CExpectedTimedOut, Format('rc=%d', [Rc]));
  Check('5c the notice names the stall', Pos('without progress', Outp) > 0, 'output=' + Outp);  // dl:ok pos-for-contains@ef94 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Rc:= RunCaptureStdout(Cmd, Outp, CLongTimeoutMs);
  Check('5d control: same sleeper under a long deadline exits 0', Rc = 0, Format('rc=%d', [Rc]));
  Check('5e control: no timeout notice', Pos('timed out', Outp) = 0, 'output=' + Outp);  // dl:ok pos-for-contains@cd8c -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
end;

{ 6: a child that writes CBigBytes as fast as it can (cmd /c type of a file)
  must not be throttled by the bounded read loop. A loop that parks
  PROCRUN_POLL_MS whenever a small pipe buffer is momentarily empty caps the
  rate near one buffer per slice (4 KB / 25 ms = 160 KB/s), so a large engine
  report would crawl -- and hit the very deadline B-19 made real. }
procedure TestThroughput;
var
  FileName: string ;
  Outp    : string ;
  Rc      : Integer;
  SW      : TStopwatch;
  Line    : string ;
  SB      : TStringBuilder;
begin
  FileName:= TPath.Combine(GS3Temp, Format('procrun-throughput-%d.txt', [GetCurrentProcessId]));
  Line:= StringOfChar('x', CBigLineLen - 2) + sLineBreak;
  SB:= TStringBuilder.Create(CBigBytes);
  try
    while SB.Length < CBigBytes do SB.Append(Line);
    TFile.WriteAllText(FileName, SB.ToString, TEncoding.ASCII);
  finally
    SB.Free;
  end;
  try
    SW:= TStopwatch.StartNew;
    Rc:= RunCaptureStdout(Format('"%s" /c type "%s"', [SysExe('cmd.exe'), FileName]), Outp, CBigRunMs);
    SW.Stop;
    Writeln(Format('      (8 MB in %d ms)', [SW.ElapsedMilliseconds]));
    Check('6a big write exits 0', Rc = 0, Format('rc=%d elapsed=%d ms', [Rc, SW.ElapsedMilliseconds]));
    Check('6b every byte arrives', Length(Outp) >= CBigBytes, Format('len=%d', [Length(Outp)]));
    Check('6c not throttled by the poll slice', SW.ElapsedMilliseconds <= CBigBoundMs,
          Format('elapsed=%d ms', [SW.ElapsedMilliseconds]));
  finally
    TFile.Delete(FileName);
  end;
end;


/// <summary>The main block of ProcRunTimeoutTests.dpr.</summary>
procedure RunProgram;
begin
  TestQuickChild;
  TestBigOutput;
  S3Timed('procrun timeout 3, silent tree', TestSilentTree);
  S3Timed('procrun timeout 4, chatty child', TestChattyChild);
  S3Timed('procrun timeout 5, sleeper', TestSleeperBothWays);
  S3Timed('procrun timeout 6, throughput', TestThroughput);
  S3Timed('procrun timeout 7, busy child', TestBusySilentChild);
end;

procedure TDLT5cs3ProcrunTimeoutTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Temp:= TDLTemp.NewTestDir('TDLT5cs3ProcrunTimeoutTest', 'program');
  GS3Rec:= FRec;
  try
    TDLProcess.AtNormalPriority(RunProgram); { the limits are 2 seconds without processor time }
  finally
    GS3Rec:= nil;
  end;
end;

procedure TDLT5cs3ProcrunTimeoutTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs3ProcrunTimeoutTest.T5cs3ProcrunTimeoutCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5cs3ProcrunTimeoutCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs3ProcrunTimeoutTest);

end.
