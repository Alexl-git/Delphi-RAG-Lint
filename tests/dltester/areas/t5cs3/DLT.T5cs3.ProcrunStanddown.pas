unit DLT.T5cs3.ProcrunStanddown;

/// <summary>Twin of tests\plugin\run_procrun_standdown.ps1 (ProcRunStandDownTests.dpr, linked in-process over src\delphi-plugin\DragLint.Plugin.ProcRun.pas): a cancel with a stand-down grace first asks the child over its control channel, and kills the tree only when the grace ends.</summary>
/// <remarks>18 tests = the program's 15 checks (S1a-d, S2a-e, S3a-c, S4a-c) and S5a-c (2.10): a child that opens its pipe after the cancel is still asked. The child is DLTester1.exe itself: this unit's initialization answers `--t5cs3-standdown &lt;mode&gt;` (the program's `--child &lt;mode&gt;`) and halts before DUnitX starts. Category t5cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_procrun_standdown.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs3')]
  TDLT5cs3ProcrunStanddownTest = class
  strict private
    FRec: TS3Rec;
  public
    /// <summary>Runs the program's cases once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id (C01 ...).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T5cs3ProcrunStanddownCheck(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Diagnostics,
  DRagLint.Core.ControlChannel,
  DragLint.Plugin.ProcRun;

const
  CHECKS = 18;
  CHILD_SWITCH = '--t5cs3-standdown';
  CCancelAfterMs = 1500;  // the cancel lands this long after the child starts
  CChildLifeMs   = 30000; // a child that is never stopped ends by itself after this
  CExitRolledBack = 1;    // what the cycle-fix engine exits with after a stand-down
  CNoChannelExit = 3;
  CGraceLongMs = 10000;
  CGraceShortMs = 2000;
  CInsideLongMs = 8000;
  CEarlyToleranceMs = 250;
  CLateBoundMs = 12000;
  CAtOnceSlackMs = 1500;
  CPidDigits = 12;
  CPipeLateMs = 4000;     // the "late" child has no pipe before this; its cancel lands at CCancelAfterMs

procedure Check(const AName: string; AOk: Boolean; const ADetail: string = '');
begin
  S3Check(AName + (if AOk then '' else ' ' + ADetail), AOk);
end;

{ ---- the child ---- }

procedure RunChild(const AMode: string);
begin
  var Ctl: TControlChannel:= nil;
  if AMode = 'late' then Sleep(CPipeLateMs);
  if AMode <> 'none' then
  begin
    Ctl:= TControlChannel.Create([], 'test', 'test');
    var Err: string;
    if not Ctl.Start(Err) then
    begin
      Writeln('child: channel not started: ', Err);
      Halt(CNoChannelExit);  // dl:ok halt-in-library@2680 -- REVIEWED 2026-12-07 DTEST5C: child-process switch: DLTester1.exe re-launched as the ported program's own child ends here before DUnitX starts; never reached in a test run
    end;
  end;
  try
    Writeln('ready ', GetCurrentProcessId);
    Flush(Output);
    if (AMode = 'honour') or (AMode = 'late') then
    begin
      if (WaitForSingleObject(Ctl.RequestEvent, CChildLifeMs) = WAIT_OBJECT_0) and Ctl.StandDownRequested then
      begin
        Writeln('cancelled -- rolled back');
        Flush(Output);
        Ctl.StandDownComplete;
        ExitCode:= CExitRolledBack;
        Exit;
      end;
    end
    else
      Sleep(CChildLifeMs);
    Writeln('child: never stopped');
  finally
    Ctl.Free;
  end;
end;

{ ---- the runner side ---- }

function ChildPid(const AOutput: string): DWORD;
begin
  Result:= 0;
  var P: Integer:= Pos('ready ', AOutput);
  if P = 0 then
    Exit;
  Result:= StrToIntDef(Trim(Copy(AOutput, P + Length('ready '), CPidDigits).Split([#13, #10])[0]), 0);
end;

function IsAlive(APid: DWORD): Boolean;
begin
  var H: THandle:= OpenProcess(SYNCHRONIZE, False, APid);
  if H = 0 then
    Exit(False);
  try
    Result:= WaitForSingleObject(H, 0) = WAIT_TIMEOUT;
  finally
    CloseHandle(H);
  end;
end;

{ Runs `<self> --t5cs3-standdown <mode>`, sets the cancel CCancelAfterMs later; returns the exit code. }
function RunCancelled(const AMode: string; AGraceMs: Integer; out AOutput: string; out AMs: Int64): Integer;
begin
  var Ev: THandle:= CreateEvent(nil, True, False, nil);
  try
    TThread.CreateAnonymousThread(
      procedure  // dl:ok exception-escapes-thread@0487 -- REVIEWED 2026-12-07 DTEST5C: test worker ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; an exception in it leaves its done flag unset and the waiting check fails
      begin
        Sleep(CCancelAfterMs);
        SetEvent(Ev);  // dl:ok ignored-must-use-result@3e00 -- REVIEWED 2026-12-07 DTEST5C: test setup call ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; a failure shows as the failed check that follows
      end).Start;
    var Watch: TStopwatch:= TStopwatch.StartNew;
    Result:= RunCaptureStdout(Format('"%s" %s %s', [ParamStr(0), CHILD_SWITCH, AMode]), AOutput, 0, Ev, AGraceMs);
    AMs:= Watch.ElapsedMilliseconds;
  finally
    Sleep(CCancelAfterMs); { the timer thread has set the event before the handle goes }
    CloseHandle(Ev);
  end;
end;

procedure Tests;
var
  Output: string;
  Ms: Int64;
begin
  var Code: Integer:= RunCancelled('honour', CGraceLongMs, Output, Ms);
  Check('S1a the child''s own exit code (1), not the cancelled code', Code = CExitRolledBack, Format('code=%d ms=%d out=%s', [Code, Ms, Output]));
  Check('S1b its "cancelled -- rolled back" line is in the output', Pos('cancelled -- rolled back', Output) > 0, Output);  // dl:ok pos-for-contains@9985 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('S1c no kill line', Pos('killed', Output) = 0, Output);  // dl:ok pos-for-contains@20cd -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('S1d well inside the 10 s grace', Ms < CInsideLongMs, Format('ms=%d', [Ms]));
  Code:= RunCancelled('ignore', CGraceShortMs, Output, Ms);
  Check('S2a PROCRUN_CANCELLED_EXIT_CODE', Code = PROCRUN_CANCELLED_EXIT_CODE, Format('code=%d out=%s', [Code, Output]));
  Check('S2b not before the grace ended (cancel at 1.5 s + 2 s grace)', Ms >= CCancelAfterMs + CGraceShortMs - CEarlyToleranceMs, Format('ms=%d', [Ms]));
  Check('S2c and not long after it', Ms < CLateBoundMs, Format('ms=%d', [Ms]));
  Check('S2d the "did not stand down" line', Pos('did not stand down', Output) > 0, Output);  // dl:ok pos-for-contains@8fc1 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('S2e the child is gone', (ChildPid(Output) <> 0) and not IsAlive(ChildPid(Output)), Format('pid=%d', [ChildPid(Output)]));
  Code:= RunCancelled('none', CGraceShortMs, Output, Ms);
  Check('S3a PROCRUN_CANCELLED_EXIT_CODE', Code = PROCRUN_CANCELLED_EXIT_CODE, Format('code=%d out=%s', [Code, Output]));
  Check('S3b after the grace', Ms >= CCancelAfterMs + CGraceShortMs - CEarlyToleranceMs, Format('ms=%d', [Ms]));
  Check('S3c the child is gone', (ChildPid(Output) <> 0) and not IsAlive(ChildPid(Output)), Format('pid=%d', [ChildPid(Output)]));
  Code:= RunCancelled('honour', 0, Output, Ms);
  Check('S4a PROCRUN_CANCELLED_EXIT_CODE', Code = PROCRUN_CANCELLED_EXIT_CODE, Format('code=%d out=%s', [Code, Output]));
  Check('S4b at once (no grace)', Ms < CCancelAfterMs + CAtOnceSlackMs, Format('ms=%d', [Ms]));
  Check('S4c the plain cancelled line, no stand-down', (Pos('cancelled; the child process tree was killed', Output) > 0)  // dl:ok pos-for-contains@557f -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    and (Pos('cancelled -- rolled back', Output) = 0), Output);  // dl:ok pos-for-contains@5d42 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Code:= RunCancelled('late', CGraceLongMs, Output, Ms);
  Check('S5a a child without a pipe at the cancel is asked again: its own exit code', Code = CExitRolledBack, Format('code=%d ms=%d out=%s', [Code, Ms, Output]));
  Check('S5b its "cancelled -- rolled back" line is in the output', Output.Contains('cancelled -- rolled back'), Output);
  Check('S5c inside the 10 s grace', Ms < CCancelAfterMs + CGraceLongMs, Format('ms=%d', [Ms]));
end;

procedure TDLT5cs3ProcrunStanddownTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Rec:= FRec;
  try
    Tests;
  finally
    GS3Rec:= nil;
  end;
end;

procedure TDLT5cs3ProcrunStanddownTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs3ProcrunStanddownTest.T5cs3ProcrunStanddownCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  if (ParamCount = 2) and (ParamStr(1) = CHILD_SWITCH) then
  begin
    RunChild(ParamStr(2));
    Halt(ExitCode);  // dl:ok halt-in-library@559a -- REVIEWED 2026-12-07 DTEST5C: child-process switch: DLTester1.exe re-launched as the ported program's own child ends here before DUnitX starts; never reached in a test run
  end;
  TC4Registry.Add('T5cs3ProcrunStanddownCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs3ProcrunStanddownTest);

end.
