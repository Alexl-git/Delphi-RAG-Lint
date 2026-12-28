unit DLT.T4e6.CyclefixProgress;

/// <summary>Twin of run_cyclefix_progress.ps1: while `cycles --fix` waits on its baseline build it shows progress and stays
/// cancellable. P1 stderr repeats `cycles --fix: baseline build -- n s` with growing seconds; P2 the heartbeat pipe answers
/// `cycles --fix` / baseline build with an advancing seq; P3 `shutdown --db` cancels the run (exit 1, `cancelled`, the parked
/// build tree gone); P4 stdout stays one cycle-fix/1 document.</summary>
/// <remarks>ENGDCC: the run is the engine exe started asynchronously (stdout / stderr into files, the runner's Start-Process
/// shape) while one TT4eDcc gate slot is held; its build environment is a fake rsvars.bat that calls the real one and then
/// parks in a ping to a unique 127.x.y.z host. The demo copy, its DB and the empty library DB live in a TT4e6Fx scratch folder;
/// index runs in process (TT4e6Fx.Run), `shutdown --db` runs the engine exe. The ping is found by its command line (ToolHelp
/// snapshot + NtQueryInformationProcess, the runner uses Win32_Process); the run and its tree live in a job object that is
/// terminated at the end (the runner's Kill($true)). 6 checks -> 6 tests. A SKIP of the runner (no rsvars.bat) passes every
/// test with its SKIP text. Category t4e6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_progress.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e6')]
  TDLT4e6CyclefixProgressTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Starts the parked run, samples progress and heartbeat, cancels it, records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e6CyclefixProgressCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  Winapi.TlHelp32,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Diagnostics,
  System.RegularExpressions,
  DLT.Compiler,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e6.Common;

type
  /// <summary>UNICODE_STRING as NtQueryInformationProcess(ProcessCommandLineInformation) returns it.</summary>
  TPgUnicodeStr = record
    Length: Word;
    MaximumLength: Word;
    Buffer: PWideChar;
  end;
  PPgUnicodeStr = ^TPgUnicodeStr;

  /// <summary>Parse-Beat's result.</summary>
  TPgBeat = record
    Valid: Boolean;
    Seq: Int64;
    Action, Step: string;
  end;

const
  C_SETUP = 'setup: demo indexed';
  C_PARKED = 'setup: the baseline build parked';
  C_P1 = 'P1 stderr repeats a progress line naming the baseline build, seconds growing';
  C_P2 = 'P2 the heartbeat says cycles --fix / baseline build and its seq advances';
  C_P3 = 'P3 shutdown cancels: exit 1, cancelled, the parked build tree is gone';
  C_P4 = 'P4 stdout is one cycle-fix/1 document (no progress on stdout)';
  PROCESS_QUERY_LIMITED = $1000;
  PROCESS_COMMAND_LINE_INFO = 60;
  CMDLINE_BUF = 70000;
  PIPE_CONNECT_MS = 500;
  PIPE_READ_MS = 30000;
  PIPE_POLL_MS = 10;
  PIPE_BUF = 4096;
  LF_BYTE = 10;
  WAIT_STEP_MS = 250;
  PARK_WAIT_S = 120;
  BEAT_GAP_MS = 2500;
  PROGRESS_WAIT_S = 45;
  EXIT_WAIT_S = 60;
  KILL_WAIT_MS = 10000;
  SHUTDOWN_TIMEOUT_MS = 120000;
  BEAT_FIELDS = 6;
  HOST_MIN = 2;
  HOST_SPAN = 248;
  PROGRESS_RX = '(?m)^cycles --fix: baseline build -- (\d+) s\b';

function NtQueryInformationProcess(pHandle: THandle; pClass: Cardinal; pInfo: Pointer; pLen: Cardinal;
  pRetLen: PCardinal): Integer; stdcall; external 'ntdll.dll';
function ConvertSidToStringSidW(pSid: PSID; var pStr: PWideChar): BOOL; stdcall; external 'advapi32.dll';
function PgProcessIdToSessionId(pPid: DWORD; var pSession: DWORD): BOOL; stdcall; external 'kernel32.dll'
  name 'ProcessIdToSessionId';

function Ids: TArray<string>;
begin
  Result:= [C_SETUP, C_PARKED, C_P1, C_P2, C_P3, C_P4];
end;

function MatchI(const pText, pRx: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText.Replace(#13#10, #10), pRx, [roIgnoreCase]);
end;

/// <summary>The command line of a process, '' when it cannot be read.</summary>
function CmdLineOf(pPid: DWORD): string;
begin
  Result:= '';
  var H: THandle:= OpenProcess(PROCESS_QUERY_LIMITED, False, pPid);
  if H = 0 then
    Exit;
  try
    var Buf: TBytes;
    SetLength(Buf, CMDLINE_BUF);
    var Ret: Cardinal:= 0;
    if NtQueryInformationProcess(H, PROCESS_COMMAND_LINE_INFO, @Buf[0], Length(Buf), @Ret) = 0 then
    begin
      var U: PPgUnicodeStr:= PPgUnicodeStr(@Buf[0]);
      SetString(Result, U.Buffer, U.Length div SizeOf(WideChar));
    end;
  finally
    CloseHandle(H);
  end;
end;

/// <summary>Parked: the ping.exe processes whose command line names the unique host.</summary>
function ParkedPids(const pHost: string): TArray<DWORD>;
begin
  Result:= [];
  var Snap: THandle:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snap = INVALID_HANDLE_VALUE then
    Exit;
  try
    var E: TProcessEntry32;
    E.dwSize:= SizeOf(E);
    var Ok: Boolean:= Process32First(Snap, E);
    while Ok do
    begin
      if SameText(string(PChar(@E.szExeFile[0])), 'ping.exe') and CmdLineOf(E.th32ProcessID).Contains(pHost) then
        Result:= Result + [E.th32ProcessID];
      Ok:= Process32Next(Snap, E);
    end;
  finally
    CloseHandle(Snap);
  end;
end;

procedure StopParked(const pHost: string);
begin
  for var Pid: DWORD in ParkedPids(pHost) do
  begin
    var H: THandle:= OpenProcess(PROCESS_TERMINATE, False, Pid);
    if H <> 0 then
    try
      TerminateProcess(H, 1);
    finally
      CloseHandle(H);
    end;
  end;
end;

/// <summary>Read-Text: a file another process still writes, '' when missing.</summary>
function ReadText(const pPath: string): string;
begin
  if not TFile.Exists(pPath) then
    Exit('');
  var S: TFileStream:= TFileStream.Create(pPath, fmOpenRead or fmShareDenyNone);
  try
    var R: TStreamReader:= TStreamReader.Create(S, TEncoding.UTF8, True);
    try
      Result:= R.ReadToEnd;
    finally
      R.Free;
    end;
  finally
    S.Free;
  end;
end;

function WaitFor(const pCond: TFunc<Boolean>; pSeconds: Integer): Boolean;
begin
  var SW: TStopwatch:= TStopwatch.StartNew;
  while SW.Elapsed.TotalSeconds < pSeconds do
  begin
    if pCond() then
      Exit(True);
    Sleep(WAIT_STEP_MS);
  end;
  Result:= pCond();
end;

function HasExited(pProcess: THandle): Boolean;
begin
  Result:= WaitForSingleObject(pProcess, 0) = WAIT_OBJECT_0;
end;

/// <summary>The string SID of the current user.</summary>
function UserSid: string;
begin
  Result:= '';
  var Tok: THandle;
  if not OpenProcessToken(GetCurrentProcess, TOKEN_QUERY, Tok) then
    Exit;
  try
    var Len: DWORD:= 0;
    GetTokenInformation(Tok, TokenUser, nil, 0, Len);
    var Buf: TBytes;
    SetLength(Buf, Len);
    if not GetTokenInformation(Tok, TokenUser, @Buf[0], Len, Len) then
      Exit;
    var S: PWideChar:= nil;
    if ConvertSidToStringSidW(PTokenUser(@Buf[0]).User.Sid, S) then
    try
      Result:= S;
    finally
      LocalFree(HLOCAL(S));
    end;
  finally
    CloseHandle(Tok);
  end;
end;

/// <summary>BeatLeaf: the heartbeat pipe name of one engine process.</summary>
function BeatLeaf(pPid: DWORD): string;
begin
  var Sess: DWORD:= 0;
  PgProcessIdToSessionId(GetCurrentProcessId, Sess);
  Result:= 'drag-lint-beat-' + UserSid + '-s' + Sess.ToString + '-p' + pPid.ToString;
end;

/// <summary>Send-Pipe: one request line, the reply up to its LF; '' on any failure (connect within 500 ms).</summary>
function SendPipe(const pLeaf, pMsg: string): string;
begin
  Result:= '';
  var Name: string:= '\\.\pipe\' + pLeaf;
  var SW: TStopwatch:= TStopwatch.StartNew;
  var H: THandle;
  repeat
    H:= CreateFile(PChar(Name), GENERIC_READ or GENERIC_WRITE, 0, nil, OPEN_EXISTING, FILE_FLAG_OVERLAPPED, 0);
    if H <> INVALID_HANDLE_VALUE then
      Break;
    if GetLastError = ERROR_PIPE_BUSY then
      WaitNamedPipe(PChar(Name), PIPE_POLL_MS)
    else
      Sleep(PIPE_POLL_MS);
  until SW.ElapsedMilliseconds >= PIPE_CONNECT_MS;
  if H = INVALID_HANDLE_VALUE then
    Exit;
  var Ev: THandle:= CreateEvent(nil, True, False, nil);
  try
    var Ov: TOverlapped;
    FillChar(Ov, SizeOf(Ov), 0);
    Ov.hEvent:= Ev;
    var Req: TBytes:= TEncoding.UTF8.GetBytes(pMsg + #10);
    var N: DWORD:= 0;
    if not WriteFile(H, Req[0], Length(Req), N, @Ov) and (GetLastError <> ERROR_IO_PENDING) then
      Exit;
    if not GetOverlappedResult(H, Ov, N, True) then
      Exit;
    FlushFileBuffers(H);
    var Acc: TBytes:= [];
    var Buf: TBytes;
    SetLength(Buf, PIPE_BUF);
    while True do
    begin
      Win32Check(ResetEvent(Ev));
      if not ReadFile(H, Buf[0], PIPE_BUF, N, @Ov) and (GetLastError <> ERROR_IO_PENDING) then
        Break;
      if WaitForSingleObject(Ev, PIPE_READ_MS) <> WAIT_OBJECT_0 then
      begin
        CancelIo(H);
        GetOverlappedResult(H, Ov, N, True);
        Break;
      end;
      if not GetOverlappedResult(H, Ov, N, False) or (N = 0) then
        Break;
      Acc:= Acc + Copy(Buf, 0, N);
      if Buf[N - 1] = LF_BYTE then
        Break;
    end;
    Result:= TEncoding.UTF8.GetString(Acc).TrimRight([#13, #10]);
  finally
    CloseHandle(Ev);
    CloseHandle(H);
  end;
end;

/// <summary>Parse-Beat: the beat=seq|action|step|..|..|.. field of a status reply.</summary>
function ParseBeat(const pReply: string): TPgBeat;
begin
  Result.Valid:= False;
  Result.Seq:= 0;
  for var F: string in TRegEx.Split(pReply, #9) do
    if F.StartsWith('beat=') then
    begin
      var P: TArray<string>:= TRegEx.Split(F.Substring(Length('beat=')), '\|');
      if Length(P) = BEAT_FIELDS then
      begin
        Result.Valid:= True;
        Result.Seq:= StrToInt64(P[0]);
        Result.Action:= P[1];
        Result.Step:= P[2];
        Exit;
      end;
    end;
end;

function BeatText(const pB: TPgBeat): string;
begin
  Result:= (if pB.Valid then 'Seq=' + pB.Seq.ToString + ' Action=' + pB.Action + ' Step=' + pB.Step else 'null');
end;

/// <summary>Starts a command line with stdout / stderr into files (stdin NUL), suspended, put into pJob, then resumed.</summary>
procedure SpawnToFiles(const pExe, pCmd, pCwd, pOut, pErr: string; pJob: THandle; out pPi: TProcessInformation);
begin
  var SA: TSecurityAttributes;
  SA.nLength:= SizeOf(SA);
  SA.lpSecurityDescriptor:= nil;
  SA.bInheritHandle:= True;
  var HOut: THandle:= CreateFile(PChar(pOut), GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE, @SA, CREATE_ALWAYS,
    FILE_ATTRIBUTE_NORMAL, 0);
  var HErr: THandle:= CreateFile(PChar(pErr), GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE, @SA, CREATE_ALWAYS,
    FILE_ATTRIBUTE_NORMAL, 0);
  var HIn: THandle:= CreateFile('NUL', GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE, @SA, OPEN_EXISTING, 0, 0);
  try
    if (HOut = INVALID_HANDLE_VALUE) or (HErr = INVALID_HANDLE_VALUE) or (HIn = INVALID_HANDLE_VALUE) then
      RaiseLastOSError;
    var SI: TStartupInfo;
    FillChar(SI, SizeOf(SI), 0);
    SI.cb:= SizeOf(SI);
    SI.dwFlags:= STARTF_USESTDHANDLES;
    SI.hStdInput:= HIn;
    SI.hStdOutput:= HOut;
    SI.hStdError:= HErr;
    var Cmd: string:= pCmd;
    UniqueString(Cmd);
    if not CreateProcess(PChar(pExe), PChar(Cmd), nil, nil, True, CREATE_NO_WINDOW or CREATE_SUSPENDED, nil, PChar(pCwd), SI, pPi) then
      RaiseLastOSError;
    AssignProcessToJobObject(pJob, pPi.hProcess);
    ResumeThread(pPi.hThread);
  finally
    if HOut <> INVALID_HANDLE_VALUE then
      CloseHandle(HOut);
    if HErr <> INVALID_HANDLE_VALUE then
      CloseHandle(HErr);
    if HIn <> INVALID_HANDLE_VALUE then
      CloseHandle(HIn);
  end;
end;

procedure TDLT4e6CyclefixProgressTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat (' + T4E_RSVARS + ') -- the gate needs dcc';
    Exit;
  end;
  Randomize;
  var Host: string:= Format('127.%d.%d.%d', [HOST_MIN + Random(HOST_SPAN), HOST_MIN + Random(HOST_SPAN), HOST_MIN + Random(HOST_SPAN)]);
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t4e6cycprogress');
  var Job: THandle:= 0;
  var PI: TProcessInformation;
  FillChar(PI, SizeOf(PI), 0);
  var Held: IT4eSlot:= nil; // dl:ok write-only-local@a59a -- REVIEWED 2026-12-06 DTEST4E t4e6: the reference IS the held gate slot; dropping it releases the slot
  try
    try
      // setup: demo copy + its DB, an empty library DB, a build environment that parks at once
      var Proj: string:= Fx.P('proj');
      TDirectory.CreateDirectory(Proj);
      for var F: string in TDirectory.GetFiles(TDLPaths.Repo('circular-demo')) do
      begin
        var Ext: string:= TPath.GetExtension(F);
        if SameText(Ext, '.pas') or SameText(Ext, '.dpr') or SameText(Ext, '.dproj') then
          TFile.Copy(F, TPath.Combine(Proj, TPath.GetFileName(F)), True);
      end;
      var Dproj: string:= TPath.Combine(Proj, 'CircularDemo.dproj');
      var Db: string:= Fx.P('demo.sqlite');
      var IndexLog: string:= Fx.Run(['index', '--project', Dproj, '--db', Db]).Out;
      var EmptyDir: string:= Fx.P('empty');
      TDirectory.CreateDirectory(EmptyDir);
      var Lib: string:= Fx.P('lib.sqlite');
      Fx.Run(['index', EmptyDir, '--db', Lib]);
      var Fake: string:= Fx.P('rsvars.bat');
      TFile.WriteAllText(Fake, '@echo off'#13#10 + StudioCall + #13#10'if not exist "%~dp0read" (echo x> "%~dp0read" & exit /b 0)'#13#10'ping -n 600 ' + Host + ' > nul'#13#10,
        TEncoding.ASCII);
      FRec.Add(C_SETUP, TFile.Exists(Db), IndexLog);

      // the run: a dry run, no --build-timeout (unbounded, the IDE's shape)
      var Q: TArray<string>:= [];
      var RunArgs: TArray<string>:= ['cycles', '--fix', '--project', Dproj, '--db', Db, '--library-db', Lib, '--unit',
        'demogageport', '--format', 'json', '--rsvars', Fake];
      for var A: string in RunArgs do
        Q:= Q + [(if TRegEx.IsMatch(A, '\s') then '"' + A + '"' else A)];
      var OutF: string:= Fx.P('run.out');
      var ErrF: string:= Fx.P('run.err');
      Held:= TT4eDcc.Slot(False);
      Job:= CreateJobObject(nil, nil);
      if Job = 0 then
        RaiseLastOSError;
      SpawnToFiles(TDLPaths.EngineExe, '"' + TDLPaths.EngineExe + '" ' + string.Join(' ', Q), Fx.Work, OutF, ErrF, Job, PI);
      var Run: THandle:= PI.hProcess;
      var Parked: Boolean:= WaitFor(
        function: Boolean
        begin
          Result:= (Length(ParkedPids(Host)) > 0) or HasExited(Run);
        end, PARK_WAIT_S);
      FRec.Add(C_PARKED, Parked and not HasExited(Run), 'exited=' + BoolToStr(HasExited(Run), True) + ' ' + ReadText(OutF) +
        ReadText(ErrF));

      var Leaf: string:= BeatLeaf(PI.dwProcessId);
      var B1: TPgBeat:= ParseBeat(SendPipe(Leaf, 'status'#9'beat'));
      Sleep(BEAT_GAP_MS);
      var B2: TPgBeat:= ParseBeat(SendPipe(Leaf, 'status'#9'beat'));
      var Two: Boolean:= WaitFor(
        function: Boolean
        begin
          Result:= TRegEx.Matches(ReadText(ErrF).Replace(#13#10, #10), PROGRESS_RX).Count >= 2;
        end, PROGRESS_WAIT_S);
      var Secs: TArray<Integer>:= [];
      for var M: TMatch in TRegEx.Matches(ReadText(ErrF).Replace(#13#10, #10), PROGRESS_RX) do
        Secs:= Secs + [StrToInt(M.Groups[1].Value)];
      FRec.Add(C_P1, Two and (Length(Secs) >= 2) and (Secs[High(Secs)] > Secs[0]), 'stderr: ' + ReadText(ErrF));
      var BeatOk: Boolean:= B1.Valid and B2.Valid and SameText(B1.Action, 'cycles --fix') and MatchI(B2.Step, '^baseline build') and
        (B2.Seq > B1.Seq);
      FRec.Add(C_P2, BeatOk, 'b1=' + BeatText(B1) + ' b2=' + BeatText(B2));

      var Sd: string:= TDLProcess.Run(TDLPaths.EngineExe, ['shutdown', '--db', Db, '--wait', '60'], Fx.Work,
        SHUTDOWN_TIMEOUT_MS).Both;
      var Exited: Boolean:= WaitFor(
        function: Boolean
        begin
          Result:= HasExited(Run);
        end, EXIT_WAIT_S);
      if not Exited then
      begin
        TerminateJobObject(Job, 1);
        WaitForSingleObject(Run, KILL_WAIT_MS);
      end;
      var Text: string:= ReadText(OutF);
      var Code: DWORD:= 0;
      GetExitCodeProcess(Run, Code);
      var ParkedLeft: Integer:= Length(ParkedPids(Host));
      FRec.Add(C_P3, Exited and (Code = 1) and MatchI(Text, 'cancelled') and (ParkedLeft = 0),
        'exit=' + Code.ToString + ' parked=' + ParkedLeft.ToString + ' shutdown: ' + Sd + ' out: ' + Text);
      var Doc: TJSONValue:= TJSONValue.ParseJSONValue(Text.Trim);
      try
        var Schema: string:= '';
        if Doc is TJSONObject then
          Schema:= Doc.GetValue<string>('schema', '');
        FRec.Add(C_P4, (Doc is TJSONObject) and SameText(Schema, 'cycle-fix/1') and
          not MatchI(Text, 'cycles --fix: baseline build --'), Text);
      finally
        Doc.Free;
      end;
      StopParked(Host);
    except
      on E: Exception do
        TT4e6.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    StopParked(Host);
    if Job <> 0 then
    begin
      TerminateJobObject(Job, 1);
      CloseHandle(Job);
    end;
    if PI.hProcess <> 0 then
    begin
      WaitForSingleObject(PI.hProcess, KILL_WAIT_MS);
      CloseHandle(PI.hProcess);
      CloseHandle(PI.hThread);
    end;
    Held:= nil;
    Fx.Free;
  end;
end;

procedure TDLT4e6CyclefixProgressTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e6CyclefixProgressTest.TT4e6CyclefixProgressCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e6CyclefixProgressCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e6CyclefixProgressTest);

end.
