unit DLT.T4ds1b.Common;

/// <summary>Shared helpers of the t4ds1b twins (DTEST4D slice 1b, 1.69): a spawned engine observed from outside over its HEARTBEAT named pipe while it runs (run_engine_heartbeat_guard).</summary>
/// <remarks>TDLProcess.Run is run-to-completion and does not return the child pid, so the engine runs on a worker thread (TBeatRun) and the pid is found from the new pipe name drag-lint-beat-&lt;sid&gt;-s&lt;session&gt;-p&lt;pid&gt; whose process image is the engine exe. The Job Object of TDLProcess.Run kills the whole tree at the hard limit, whatever the test does.</remarks>

interface

uses
  System.SysUtils,
  System.Classes,
  DLT.Process;

type
  /// <summary>One beat sample parsed from `status&lt;TAB&gt;beat`: beat=seq|action|step|n|total|x.</summary>
  TBeat = record
    /// <summary>Strictly growing sequence number.</summary>
    Seq: Int64;
    /// <summary>The engine action (index, lint-all ...).</summary>
    Action: string;
    /// <summary>The step text.</summary>
    Step: string;
    /// <summary>Progress counter.</summary>
    N: Int64;
    /// <summary>Progress total.</summary>
    Total: Int64;
  end;

  /// <summary>One engine run on a worker thread; the result is kept for the sampler.</summary>
  TBeatRun = class(TThread)
  strict private
    FExe: string;
    FArgs: TArray<string>;
    FWork: string;
    FLimitMs: Cardinal;
    FOutcome: TDLProcResult;
    FError: string;
  public
    /// <summary>Prepares a run; the caller starts it with Start.</summary>
    /// <param name="pExe">The engine exe.</param>
    /// <param name="pArgs">The arguments.</param>
    /// <param name="pWork">The working folder.</param>
    /// <param name="pLimitMs">Hard limit: at expiry the whole job is terminated.</param>
    constructor Create(const pExe: string; const pArgs: array of string; const pWork: string; pLimitMs: Cardinal);
    /// <summary>The finished run (valid after the thread ended).</summary>
    property Outcome: TDLProcResult read FOutcome;
    /// <summary>What the run raised instead of ending ('' when it ended normally).</summary>
    property Error: string read FError;
  protected
    /// <summary>Runs the child to its end or to the hard limit; an exception is kept in Error, never raised on the thread.</summary>
    procedure Execute; override;
  end;

  /// <summary>What Sample collected over one run.</summary>
  TBeatSampled = record
    /// <summary>Every beat read while the engine ran.</summary>
    Samples: TArray<TBeat>;
    /// <summary>Exit code of the run (-1 on timeout, -2 when the run raised).</summary>
    ExitCode: Integer;
    /// <summary>Reply to a plain `status` (after 2 samples) or '' when never asked.</summary>
    Plain: string;
    /// <summary>Reply of the optional mid probe (after 3 samples) or ''.</summary>
    Mid: string;
    /// <summary>True when a heartbeat pipe of the engine image appeared at all (even when no sample could be read).</summary>
    PipeSeen: Boolean;
  end;

  /// <summary>Static helpers of the heartbeat twin.</summary>
  TBeatKit = class
  public
    /// <summary>Sends one line to a named pipe of this machine and reads the reply line.</summary>
    /// <param name="pLeaf">Pipe leaf name (after \\.\pipe\).</param>
    /// <param name="pMsg">Message without the line feed.</param>
    /// <param name="pTimeoutMs">Connect timeout.</param>
    /// <returns>The reply without its line end; '' when the pipe does not answer.</returns>
    class function SendPipe(const pLeaf, pMsg: string; pTimeoutMs: Cardinal): string;
    /// <summary>Parses the beat= field of a status reply.</summary>
    /// <param name="pReply">The reply text.</param>
    /// <param name="pBeat">The parsed beat.</param>
    /// <returns>True when the reply carries a six-part beat field.</returns>
    class function ParseBeat(const pReply: string; out pBeat: TBeat): Boolean;
    /// <summary>Runs the engine on a worker thread and samples its heartbeat every 250 ms until it exits.</summary>
    /// <param name="pArgs">Engine arguments.</param>
    /// <param name="pWork">Working folder of the engine.</param>
    /// <param name="pMidProbe">Pipe message sent once after 3 samples ('' = none).</param>
    /// <returns>Samples, exit code and the replies.</returns>
    class function Sample(const pArgs: array of string; const pWork: string; const pMidProbe: string): TBeatSampled;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.TlHelp32,
  System.Generics.Collections,
  System.Diagnostics,
  System.RegularExpressions,
  DLT.Paths;

const
  SAMPLE_LIMIT_MS = 120000;
  SAMPLE_GAP_MS = 250;
  CONNECT_MS = 500;
  MID_MS = 2000;
  SAMPLE_JOIN_MS = 60000;
  BEAT_PARTS = 6;
  PROCESS_QUERY_LIMITED = $1000;

function ProcessIdToSessionId(dwProcessId: DWORD; out pSessionId: DWORD): BOOL; stdcall; external kernel32;
function QueryFullProcessImageNameW(hProcess: THandle; dwFlags: DWORD; lpExeName: PWideChar; var lpdwSize: DWORD): BOOL; stdcall; external kernel32;

function BeatPipes: TArray<string>;
begin
  Result:= nil;
  var Fd: TWin32FindData;
  var H: THandle:= FindFirstFileW('\\.\pipe\*', Fd);
  if H = INVALID_HANDLE_VALUE then
    Exit;
  try
    repeat
      var N: string:= Fd.cFileName;
      if N.StartsWith('drag-lint-beat-') then
        Result:= Result + [N];
    until not FindNextFileW(H, Fd);
  finally
    Winapi.Windows.FindClose(H);
  end;
end;

{ Is process pPid a child of this tester? Another shard runs the same engine image at the same time; its pipe is not ours. }
function IsOwnChild(pPid: DWORD): Boolean;
begin
  Result:= False;
  var Snap: THandle:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snap = INVALID_HANDLE_VALUE then
    Exit;
  try
    var E: TProcessEntry32;
    E.dwSize:= SizeOf(E);
    var More: Boolean:= Process32First(Snap, E);
    while More and not Result do
    begin
      Result:= (E.th32ProcessID = pPid) and (E.th32ParentProcessID = GetCurrentProcessId);
      More:= Process32Next(Snap, E);
    end;
  finally
    CloseHandle(Snap);
  end;
end;

function ImageOf(pPid: DWORD): string;
begin
  Result:= '';
  var H: THandle:= OpenProcess(PROCESS_QUERY_LIMITED, False, pPid);
  if H = 0 then
    Exit;
  try
    var Buf: array[0..MAX_PATH * 2] of Char;
    var Sz: DWORD:= Length(Buf);
    if QueryFullProcessImageNameW(H, 0, @Buf[0], Sz) then
      Result:= string(PChar(@Buf[0]));
  finally
    CloseHandle(H);
  end;
end;

constructor TBeatRun.Create(const pExe: string; const pArgs: array of string; const pWork: string; pLimitMs: Cardinal);
begin
  inherited Create(True);
  FreeOnTerminate:= False;
  FExe:= pExe;
  FArgs:= nil;
  for var A: string in pArgs do
    FArgs:= FArgs + [A];
  FWork:= pWork;
  FLimitMs:= pLimitMs;
end;

procedure TBeatRun.Execute;
begin
  try
    FOutcome:= TDLProcess.Run(FExe, FArgs, FWork, FLimitMs);
  except  // dl:ok try-except-swallowed@0019 -- REVIEWED 2026-12-06 DTEST4D: the handler stores the exception text in Error, which the twin reports in the check detail; nothing is swallowed
    on E: Exception do
    begin
      FError:= E.ClassName + ': ' + E.Message;
      FOutcome.ExitCode:= -2;
    end;
  end;
end;

class function TBeatKit.SendPipe(const pLeaf, pMsg: string; pTimeoutMs: Cardinal): string;
begin
  Result:= '';
  var Name: string:= '\\.\pipe\' + pLeaf;
  var H: THandle:= CreateFileW(PChar(Name), GENERIC_READ or GENERIC_WRITE, 0, nil, OPEN_EXISTING, 0, 0);
  if (H = INVALID_HANDLE_VALUE) and (GetLastError = ERROR_PIPE_BUSY) and WaitNamedPipeW(PChar(Name), pTimeoutMs) then
    H:= CreateFileW(PChar(Name), GENERIC_READ or GENERIC_WRITE, 0, nil, OPEN_EXISTING, 0, 0);
  if H = INVALID_HANDLE_VALUE then
    Exit;
  try
    var Msg: TBytes:= TEncoding.UTF8.GetBytes(pMsg + #10);
    var Done: DWORD;
    if not WriteFile(H, Msg[0], Length(Msg), Done, nil) then
      Exit;
    var Acc: TBytes:= nil;
    var Buf: array[0..4095] of Byte;
    while ReadFile(H, Buf[0], SizeOf(Buf), Done, nil) and (Done > 0) do
    begin
      var Old: Integer:= Length(Acc);
      SetLength(Acc, Old + Integer(Done));
      Move(Buf[0], Acc[Old], Done);
      if Buf[Done - 1] = 10 then  // dl:ok magic-literal@51a4 -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
        Break;
    end;
    Result:= TEncoding.UTF8.GetString(Acc).TrimRight([#13, #10]);
  finally
    CloseHandle(H);
  end;
end;

class function TBeatKit.ParseBeat(const pReply: string; out pBeat: TBeat): Boolean;
begin
  Result:= False;
  pBeat:= Default(TBeat);
  for var F: string in pReply.Split([#9]) do
    if F.StartsWith('beat=') then
    begin
      var P: TArray<string>:= F.Substring(5).Split(['|']);  // dl:ok magic-literal@15cd -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
      if Length(P) = BEAT_PARTS then
      begin
        pBeat.Seq:= StrToInt64Def(P[0], -1);
        pBeat.Action:= P[1];
        pBeat.Step:= P[2];
        pBeat.N:= StrToInt64Def(P[3], -1);
        pBeat.Total:= StrToInt64Def(P[4], -1);
        Exit(True);
      end;
    end;
end;

class function TBeatKit.Sample(const pArgs: array of string; const pWork: string; const pMidProbe: string): TBeatSampled;
begin
  Result.Samples:= nil;
  Result.Plain:= '';
  Result.Mid:= '';
  Result.PipeSeen:= False;
  var Sess: DWORD:= 0;
  ProcessIdToSessionId(GetCurrentProcessId, Sess);
  var Before: TArray<string>:= BeatPipes;
  var Exe: string:= TDLPaths.EngineExe;
  var Run: TBeatRun:= TBeatRun.Create(Exe, pArgs, pWork, SAMPLE_LIMIT_MS + SAMPLE_JOIN_MS);
  try
    Run.Start;
    var Leaf: string:= '';
    var Rx: TRegEx:= TRegEx.Create('^drag-lint-beat-.+-s' + IntToStr(Sess) + '-p(\d+)$');
    var Sw: TStopwatch:= TStopwatch.StartNew;
    while (not Run.Finished) and (Sw.ElapsedMilliseconds < SAMPLE_LIMIT_MS) do
    begin
      if Leaf = '' then
        for var N: string in BeatPipes do
        begin
          var M: TMatch:= Rx.Match(N);
          if M.Success and (not TArray.Contains<string>(Before, N)) and SameText(ImageOf(StrToIntDef(M.Groups[1].Value, 0)), Exe) and IsOwnChild(StrToIntDef(M.Groups[1].Value, 0)) then
          begin
            Leaf:= N;
            Result.PipeSeen:= True;
            Break;
          end;
        end;
      if Leaf <> '' then
      begin
        var B: TBeat;
        if ParseBeat(SendPipe(Leaf, 'status'#9'beat', CONNECT_MS), B) then
          Result.Samples:= Result.Samples + [B];
        if (Result.Plain = '') and (Length(Result.Samples) >= 2) then
          Result.Plain:= SendPipe(Leaf, 'status', CONNECT_MS);
        if (pMidProbe <> '') and (Result.Mid = '') and (Length(Result.Samples) >= 3) then  // dl:ok magic-literal@81a9 -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
          Result.Mid:= SendPipe(Leaf, pMidProbe, MID_MS);
      end;
      Sleep(SAMPLE_GAP_MS);
    end;
    Run.WaitFor;
    Result.ExitCode:= Run.Outcome.ExitCode;
  finally
    Run.Free;
  end;
end;

end.
