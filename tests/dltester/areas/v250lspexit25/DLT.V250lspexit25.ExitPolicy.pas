unit DLT.V250lspexit25.ExitPolicy;

/// <summary>2.5 LSPEXIT25: a DelphiLSP.exe that TLspVerifyClient spawns runs with error mode
/// SEM_FAILCRITICALERRORS, so its (race-driven, 0xC0000005) crash at the end of a session shows no
/// Windows crash dialog on the owner's screen, while the Application-log event 1000 is still written.
/// Support case docs\support\2026-12-23-delphilsp-dcc32370-av.</summary>
/// <remarks>Checks: the parent's error mode is unchanged by a session; over up to 25 real sessions (stopping at the first crash)
/// (handshake + shutdown + exit) no top-level window of WerFault.exe appears, and when a session crashed
/// the event log has at least one event 1000 for DelphiLSP.exe. The real-session tests are skipped, with
/// the reason, when DelphiLSP.exe is not installed. Category v250lspexit25.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Crash dialog suppression for DelphiLSP sessions.</summary>
  [TestFixture]
  [Category('v250lspexit25')]
  TDLV250lspexit25ExitPolicyTest = class
  public
    /// <summary>A session leaves this process's error mode as it was.</summary>
    [Test] procedure T1ParentErrorModeRestored;
    /// <summary>The child runs with SEM_FAILCRITICALERRORS and without SEM_NOGPFAULTERRORBOX, whatever the parent's mode.</summary>
    [Test] procedure T2ChildErrorMode;
    /// <summary>No WerFault window while sessions end; a crash still reaches the Application log.</summary>
    [Test] procedure T3NoCrashDialogButEventLogged;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.DateUtils,
  System.IOUtils,
  DRagLint.LSP.VerifyClient,
  DLT.Temp,
  DLT.Process;

const
  StudioBin64 = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin64\DelphiLSP.exe'; // dl:ok hardcoded-absolute-path@efc3 -- REVIEWED 2026-12-23 LSPEXIT25: the real-session tests need the installed DelphiLSP and skip when it is absent
  HandshakeMs = 20000;
  Sessions = 25;
  WatchMs = 5000;
  PollMs = 100;
  EventQueryTimeoutMs = 60000;
  OneSecond = 1 / 86400;
  CrashCode = Cardinal($C0000005);
  ProcessDefaultHardErrorMode = 12;
  { 2.12: every child also gets SEM_NOOPENFILEERRORBOX (DRagLint.Core.JobObject); no SEM_NOGPFAULTERRORBOX, so a crash is still reported }
  ChildHardMode = SEM_NOOPENFILEERRORBOX; { ProcessDefaultHardErrorMode reads 1 (hard errors shown) for a child with error mode 0 and 0 for SEM_FAILCRITICALERRORS, i.e. inverted }
  PROCESS_QUERY_LIMITED_INFORMATION = $1000;

function QueryFullProcessImageName(pProcess: THandle; pFlags: DWORD; pName: PChar; var pSize: DWORD): BOOL; stdcall;
  external 'kernel32.dll' name 'QueryFullProcessImageNameW';

function NtQueryInformationProcess(pProcess: THandle; pClass: Integer; pInfo: Pointer; pLen: ULONG; pRetLen: PULONG): Integer; stdcall;
  external 'ntdll.dll';

var
  GWerSeen: Boolean;

/// <summary>EnumWindows callback: sets GWerSeen when the window belongs to WerFault.exe.</summary>
function WerWindow(pWnd: HWND; pParam: LPARAM): BOOL; stdcall;
var
  Pid: DWORD;
  H: THandle;
  Buf: array[0..MAX_PATH] of Char;
  Len: DWORD;
begin
  Result:= True;
  GetWindowThreadProcessId(pWnd, Pid);
  H:= OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, False, Pid);
  if H = 0 then Exit;
  try
    Len:= MAX_PATH;
    if QueryFullProcessImageName(H, 0, Buf, Len) and SameText(ExtractFileName(Buf), 'WerFault.exe') then GWerSeen:= True;
  finally
    CloseHandle(H);
  end;
end;

/// <summary>Polls the top-level windows for pMs milliseconds; true when a WerFault.exe window was seen.</summary>
function WerWindowWithin(pMs: Integer): Boolean;
var
  Stop: UInt64;
begin
  Stop:= GetTickCount64 + UInt64(pMs);
  while GetTickCount64 < Stop do
  begin
    EnumWindows(@WerWindow, 0);
    Sleep(PollMs);
  end;
  Result:= GWerSeen;
end;

/// <summary>Number of Application-log events 1000 for DelphiLSP.exe since pSince (local time); -1 = query failed.</summary>
function CrashEventsSince(pSince: TDateTime): Integer;
var
  Query, Item: string;
  Res: TDLProcResult;
begin
  Query:= '/q:*[System[(EventID=1000) and TimeCreated[@SystemTime>=''' +
    FormatDateTime('yyyy-mm-dd"T"hh":"nn":"ss".000Z"', TTimeZone.Local.ToUniversalTime(pSince)) + ''']]]';
  Res:= TDLProcess.Run('wevtutil.exe', ['qe', 'Application', Query, '/f:xml'], '', EventQueryTimeoutMs);
  if Res.ExitCode <> 0 then Exit(-1);
  Result:= 0;
  for Item in Res.StdOut.Split(['</Event>']) do
    if Item.Contains('DelphiLSP.exe') then Inc(Result);
end;

/// <summary>One session: handshake on an empty root, shutdown + exit; returns the child's exit code.</summary>
function OneSession(const pRoot: string): Cardinal;
var
  Client: TLspVerifyClient;
begin
  Client:= TLspVerifyClient.Create(StudioBin64, '');
  try
    Client.Handshake('{}', pRoot, HandshakeMs);
    Client.Shutdown;
    Result:= Client.ExitCode;
  finally
    Client.Free;
  end;
end;

procedure TDLV250lspexit25ExitPolicyTest.T1ParentErrorModeRestored;
var
  Before, After: UINT;
  Root: string;
begin
  if not TFile.Exists(StudioBin64) then
  begin
    Assert.Pass('SKIPPED: DelphiLSP.exe not installed at ' + StudioBin64);
    Exit;
  end;
  Root:= TDLTemp.NewTestDir('v250lspexit25', 'lspexit25a');
  TDirectory.CreateDirectory(Root);
  try
    Before:= SetErrorMode(0);
    SetErrorMode(Before);
    OneSession(Root);
    After:= SetErrorMode(0);
    SetErrorMode(After);
    Assert.AreEqual(Before, After, 'this process''s error mode after a session');
  finally
    TDirectory.Delete(Root, True);
  end;
end;

procedure TDLV250lspexit25ExitPolicyTest.T2ChildErrorMode;
var
  Root: string;
  Client: TLspVerifyClient;
  HostMode, Mode: UINT;
  H: THandle;
  Status: Integer;
begin
  if not TFile.Exists(StudioBin64) then
  begin
    Assert.Pass('SKIPPED: DelphiLSP.exe not installed at ' + StudioBin64);
    Exit;
  end;
  Root:= TDLTemp.NewTestDir('v250lspexit25', 'lspexit25c');
  TDirectory.CreateDirectory(Root);
  HostMode:= SetErrorMode(0); { a dialog-free mode of the harness must not hide the child's own mode }
  try
    Client:= TLspVerifyClient.Create(StudioBin64, '');
    try
      Client.Handshake('{}', Root, HandshakeMs);
      H:= OpenProcess(PROCESS_QUERY_INFORMATION, False, Client.ProcessId);
      Assert.IsTrue(H <> 0, 'open the child');
      try
        Mode:= 0;
        Status:= NtQueryInformationProcess(H, ProcessDefaultHardErrorMode, @Mode, SizeOf(Mode), nil);
      finally
        CloseHandle(H);
      end;
      Assert.AreEqual(0, Status, 'NtQueryInformationProcess');
      { SEM_NOALIGNMENTFAULTEXCEPT: SetErrorMode(0) cannot clear it, so a tester that already has it hands it to the child; not part of the contract }
      Assert.AreEqual(UINT(ChildHardMode), Mode and not SEM_NOALIGNMENTFAULTEXCEPT, 'ProcessDefaultHardErrorMode of the child');
      Client.Shutdown;
    finally
      Client.Free;
    end;
  finally
    SetErrorMode(HostMode);
    TDirectory.Delete(Root, True);
  end;
end;

procedure TDLV250lspexit25ExitPolicyTest.T3NoCrashDialogButEventLogged;
var
  Root: string;
  T0: TDateTime;
  I, Crashes: Integer;
  HostMode: UINT;
begin
  if not TFile.Exists(StudioBin64) then
  begin
    Assert.Pass('SKIPPED: DelphiLSP.exe not installed at ' + StudioBin64);
    Exit;
  end;
  Root:= TDLTemp.NewTestDir('v250lspexit25', 'lspexit25b');
  TDirectory.CreateDirectory(Root);
  try
    GWerSeen:= False;
    HostMode:= SetErrorMode(0); { the harness may run with a dialog-free mode of its own; the child must not owe its quiet to that }
    T0:= Now - OneSecond;
    Crashes:= 0;
    for I:= 1 to Sessions do
    begin
      if OneSession(Root) = CrashCode then
      begin
        Inc(Crashes);
        WerWindowWithin(WatchMs);
        Break;
      end;
    end;
    Assert.IsFalse(GWerSeen, 'a WerFault.exe window appeared (crashes=' + IntToStr(Crashes) + ')');
    if Crashes = 0 then
      Assert.Pass('SKIP: no session crashed in ' + IntToStr(Sessions) + ' runs: the event-log half is not exercised')
    else
      Assert.IsTrue(CrashEventsSince(T0) >= 1, 'Application-log event 1000 for DelphiLSP.exe (crashes=' + IntToStr(Crashes) + ')');
  finally
    SetErrorMode(HostMode);
    TDirectory.Delete(Root, True);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250lspexit25ExitPolicyTest);

end.
