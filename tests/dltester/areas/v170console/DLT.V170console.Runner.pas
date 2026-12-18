unit DLT.V170console.Runner;

/// <summary>The DL Console's engine run: output while it works, exit code, cancel of the whole process tree.</summary>
/// <remarks>White-box on DRagLint.Console.Runner with cmd.exe as the child. Category v170console.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TDLEngineRun.</summary>
  [TestFixture]
  [Category('v170console')]
  TDLTV170ConsoleRunnerTest = class
  public
    /// <summary>The exit code and every line of stdout and stderr arrive.</summary>
    [Test] procedure Run_ExitCodeAndOutput;
    /// <summary>The first line can be read while the child still works, and Create does not block.</summary>
    [Test] procedure Run_StreamsBeforeTheEnd;
    /// <summary>Cancel ends the child AND its grandchild.</summary>
    [Test] procedure Run_CancelKillsTree;
    /// <summary>Freeing a live run ends its tree too.</summary>
    [Test] procedure Run_FreeKillsTree;
    /// <summary>An exe that does not exist finishes with a message instead of raising.</summary>
    [Test] procedure Run_MissingExe;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  Winapi.TlHelp32,
  DRagLint.Console.Runner,
  DLT.Process;

const
  WAIT_MS = 20000;
  POLL_MS = 20;
  EXIT_WANTED = 3;
  { ping is the sleeping grandchild: two minutes unless it is killed }
  SLEEPER = '/c echo first& ping -n 120 127.0.0.1 >nul& echo last';
  MISSING_EXE = 'C:\no such folder\drag-lint.exe';  // dl:ok hardcoded-absolute-path@d68f -- REVIEWED 2026-12-16 CONSOLE-S1: a path that must not exist: the subject of the test

function Cmd: string;
begin
  Result := GetEnvironmentVariable('ComSpec');
end;

{ The processes pName whose parent is one of pParents. }
function ChildrenOf(const pParents: TArray<DWORD>; const pName: string): TArray<DWORD>;
var
  Snap: THandle;
  E: TProcessEntry32;
begin
  Result := nil;
  Snap := CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  try
    E.dwSize := SizeOf(E);
    if Process32First(Snap, E) then
      repeat
        for var Parent: DWORD in pParents do
          if (E.th32ParentProcessID = Parent) and SameText(E.szExeFile, pName) then
            Result := Result + [E.th32ProcessID];
      until not Process32Next(Snap, E);
  finally
    CloseHandle(Snap);
  end;
end;

{ The sleeping grandchildren of this process. }
function Sleepers: TArray<DWORD>;
begin
  Result := ChildrenOf(ChildrenOf([GetCurrentProcessId], 'cmd.exe'), 'ping.exe');
end;

function IsAlive(pPid: DWORD): Boolean;
var
  H: THandle;
begin
  H := OpenProcess(SYNCHRONIZE, False, pPid);
  Result := H <> 0;
  if not Result then
    Exit;
  Result := WaitForSingleObject(H, 0) = WAIT_TIMEOUT;
  CloseHandle(H);
end;

function WaitFor(const pCond: TFunc<Boolean>): Boolean;
var
  Stop: UInt64;
begin
  Stop := GetTickCount64 + WAIT_MS;
  repeat
    Result := pCond();
    if Result then
      Exit;
    Sleep(POLL_MS);
  until GetTickCount64 > Stop;
end;

function WaitFinished(pRun: TDLEngineRun): Boolean;
begin
  Result := WaitFor(
    function: Boolean
    begin
      Result := pRun.Finished;
    end);
end;

{ Waits for the grandchild of a SLEEPER run; 0 when it never came. }
function WaitSleeper: DWORD;
var
  Found: TArray<DWORD>;
begin
  Result := 0;
  if WaitFor(
    function: Boolean
    begin
      Found := Sleepers;
      Result := Found <> nil;
    end) then
    Result := Found[0];
end;

procedure TDLTV170ConsoleRunnerTest.Run_ExitCodeAndOutput;
var
  Run: TDLEngineRun;
  Text: string;
begin
  TDLProcess.NoteSpawn;
  Run := TDLEngineRun.Create(Cmd, '/c echo out& echo err 1>&2& exit 3');
  try
    Assert.IsTrue(WaitFinished(Run), 'finished');
    Text := Run.Drain;
    Assert.Contains(Text, 'out'#13#10);
    Assert.Contains(Text, 'err');
    Assert.AreEqual(EXIT_WANTED, Run.ExitCode);
    Assert.IsFalse(Run.Cancelled);
    Assert.AreEqual('', Run.Drain, 'drained once');
  finally
    Run.Free;
  end;
end;

procedure TDLTV170ConsoleRunnerTest.Run_StreamsBeforeTheEnd;
var
  Run: TDLEngineRun;
  Text: string;
begin
  TDLProcess.NoteSpawn;
  Run := TDLEngineRun.Create(Cmd, SLEEPER);
  try
    Assert.IsTrue(WaitFor(
      function: Boolean
      begin
        Text := Text + Run.Drain;
        Result := Text.Contains('first');
      end), 'first line');
    Assert.IsFalse(Run.Finished, 'still working');
  finally
    Run.Free;
  end;
end;

procedure TDLTV170ConsoleRunnerTest.Run_CancelKillsTree;
var
  Run: TDLEngineRun;
  Pid: DWORD;
begin
  TDLProcess.NoteSpawn;
  Run := TDLEngineRun.Create(Cmd, SLEEPER);
  try
    Pid := WaitSleeper;
    Assert.IsTrue((Pid <> 0) and IsAlive(Pid), 'positive control: the grandchild runs');
    Run.Cancel;
    Assert.IsTrue(WaitFinished(Run), 'finished');
    Assert.IsTrue(Run.Cancelled, 'cancelled');
    Assert.IsFalse(IsAlive(Pid), 'the grandchild is gone');
  finally
    Run.Free;
  end;
end;

procedure TDLTV170ConsoleRunnerTest.Run_FreeKillsTree;
var
  Run: TDLEngineRun;
  Pid: DWORD;
begin
  TDLProcess.NoteSpawn;
  Run := TDLEngineRun.Create(Cmd, SLEEPER);
  try
    Pid := WaitSleeper;
    Assert.IsTrue((Pid <> 0) and IsAlive(Pid), 'positive control: the grandchild runs');
  finally
    Run.Free;
  end;
  Assert.IsFalse(IsAlive(Pid), 'the grandchild is gone');
end;

procedure TDLTV170ConsoleRunnerTest.Run_MissingExe;
var
  Run: TDLEngineRun;
begin
  Run := TDLEngineRun.Create(MISSING_EXE, '--version');
  try
    Assert.IsTrue(WaitFinished(Run), 'finished');
    Assert.IsTrue(Run.ExitCode < 0, 'exit code');
    Assert.Contains(Run.Drain, MISSING_EXE);
  finally
    Run.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV170ConsoleRunnerTest);

end.
