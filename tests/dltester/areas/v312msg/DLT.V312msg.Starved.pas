unit DLT.V312msg.Starved;

/// <summary>A program without a sign of life: hung, or only waiting for a processor that other programs use (2.12). The plugin stops the first
/// one and leaves the second one running.</summary>
/// <remarks>The starved program is a silent loop of cmd.exe at idle priority, bound to one processor on which a thread of this test runs at
/// the highest priority for a few seconds: longer than the limit for a program without progress, shorter than the wait allowed on the main
/// thread.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>JudgeStall, WantsProcessor and the run loop of the plugin that asks them.</summary>
  [TestFixture]
  [Category('v312msg')]
  TDLTV312msgStarvedTest = class
  public
    /// <summary>The verdict from the figures alone.</summary>
    [TestCase('no thread wants to run', '60000,0,False,0')]
    [TestCase('no thread wants to run, it had time', '60000,50000,False,0')]
    [TestCase('wants to run, had a lot', '60000,50000,True,1')]
    [TestCase('wants to run, had nothing', '60000,0,True,2')]
    [TestCase('wants to run, had a little', '60000,900,True,2')]
    [TestCase('wants to run, short window', '2000,900,True,2')]
    procedure Judge(pWindowMs, pCpuMs: Int64; pWants: Boolean; pVerdict: Integer);
    /// <summary>A program that works wants the processor, one that sleeps does not, one that is gone does not.</summary>
    [Test] procedure WantsProcessor_TellsWorkFromSleep;
    /// <summary>A starved program is not stopped: it ends by itself when the processor is free again.</summary>
    [Test] procedure Run_LeavesAStarvedProgramRunning;
    /// <summary>A program that waits for nothing is stopped as before, and the message says that it hung.</summary>
    [Test] procedure Run_StopsAHungProgramAndSaysSo;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Winapi.Windows,
  DRagLint.Core.StallJudge,
  DragLint.Plugin.ProcRun;

const
  LIMIT_MS = 2000; { the limit for a program without progress }
  HOG_MS   = 6000;

type
  { Keeps one processor busy above every normal program. }
  THogThread = class(TThread)
  strict private
    FMask: NativeUInt;
  protected
    procedure Execute; override;
  public
    constructor Create(pMask: NativeUInt);
  end;

constructor THogThread.Create(pMask: NativeUInt);
begin
  FMask:= pMask;
  inherited Create(False);
end;

procedure THogThread.Execute;
begin
  SetThreadAffinityMask(GetCurrentThread, FMask);
  SetThreadPriority(GetCurrentThread, THREAD_PRIORITY_TIME_CRITICAL);
  var Stop: UInt64:= GetTickCount64 + HOG_MS;
  while GetTickCount64 < Stop do; { on purpose without a pause }
end;

function SysExe(const pName: string): string;
begin
  Result:= TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\' + pName);
end;

{ A silent loop that works for about a second. }
function LoopOf(pTurns: Integer): string;
begin
  Result:= Format('"%s" /c for /L %%i in (1,1,%d) do @rem', [SysExe('cmd.exe'), pTurns]);
end;

{ The highest processor this process may use. }
function LastProcessor: NativeUInt;
begin
  var Own, All: NativeUInt;
  Win32Check(GetProcessAffinityMask(GetCurrentProcess, Own, All));
  Result:= 1;
  while Own shr 1 <> 0 do
  begin
    Own:= Own shr 1;
    Result:= Result shl 1;
  end;
end;

procedure StartHidden(const pCommand: string; out pProcess: TProcessInformation);
begin
  var Startup: TStartupInfo:= Default(TStartupInfo);
  Startup.cb:= SizeOf(Startup);
  var Command: string:= pCommand;
  UniqueString(Command);
  Win32Check(CreateProcess(nil, PChar(Command), nil, nil, False, CREATE_NO_WINDOW, nil, nil, Startup, pProcess));
end;

procedure EndProcess(const pProcess: TProcessInformation);
begin
  TerminateProcess(pProcess.hProcess, 1);
  WaitForSingleObject(pProcess.hProcess, INFINITE);
  CloseHandle(pProcess.hThread);
  CloseHandle(pProcess.hProcess);
end;

procedure TDLTV312msgStarvedTest.Judge(pWindowMs, pCpuMs: Int64; pWants: Boolean; pVerdict: Integer);
begin
  Assert.AreEqual<Integer>(pVerdict, Ord(JudgeStall(pWindowMs, pCpuMs, pWants)));
end;

procedure TDLTV312msgStarvedTest.WantsProcessor_TellsWorkFromSleep;
var
  Work, Rest: TProcessInformation;
begin
  StartHidden(LoopOf(100000000), Work);
  try
    StartHidden(Format('"%s" -n 30 127.0.0.1', [SysExe('ping.exe')]), Rest);
    try
      Sleep(1000); { both are past their start }
      Assert.IsTrue(WantsProcessor(Work.dwProcessId), 'a loop');
      Assert.IsFalse(WantsProcessor(Rest.dwProcessId), 'a program between two pings');
    finally
      EndProcess(Rest);
    end;
  finally
    EndProcess(Work);
  end;
  Assert.IsFalse(WantsProcessor(Work.dwProcessId), 'a program that is gone');
end;

procedure TDLTV312msgStarvedTest.Run_LeavesAStarvedProgramRunning;
var
  Output: string;
begin
  var Mask: NativeUInt:= LastProcessor;
  var Hog: THogThread:= THogThread.Create(Mask);
  try
    var Code: Integer:= RunCaptureStdout(Format('"%s" /c start "" /b /wait /low /affinity %x %s', [SysExe('cmd.exe'), Mask, LoopOf(20000)]), Output, LIMIT_MS);
    Assert.AreEqual(0, Code, 'the end of the program itself: ' + Output);
    Assert.DoesNotContain(Output, 'timed out');
  finally
    Hog.WaitFor;
    Hog.Free;
  end;
end;

procedure TDLTV312msgStarvedTest.Run_StopsAHungProgramAndSaysSo;
var
  Output: string;
begin
  var Code: Integer:= RunCaptureStdout(Format('"%s" /c "%s" -n 20 127.0.0.1 >nul', [SysExe('cmd.exe'), SysExe('ping.exe')]), Output, LIMIT_MS);
  Assert.AreEqual(PROCRUN_TIMED_OUT_EXIT_CODE, Code, Output);
  Assert.Contains(Output, 'timed out after 2 s without progress');
  Assert.Contains(Output, 'hung: none of its threads asks for the processor');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312msgStarvedTest);

end.
