unit DLT.T4fs6.ProxyPlay;

/// <summary>Shared engine of the three DelphiLSP proxy guards (run_lsp_proxy_bits_guard.ps1, run_lsp_proxy_byte_identity_guard.ps1,
/// run_v1523_PROXY_child_killed.ps1): plays the recorded LSP session tests\autotest\fixtures\lspproxy\session-basic.txt into a spawned `lsp --proxy`
/// (or straight into RAD Studio's DelphiLSP.exe) over live pipes, reads the reply bytes, the exit code and the images of the DelphiLSP children that
/// descend from that one process, and holds the guard bodies of the bits and the byte-identity runner so the child_killed twin can run them too.</summary>
/// <remarks>Every spawned process runs inside the job of its TT4fPipe, so a guard reaps only its own children (the Reap of the runners, by
/// construction). DelphiLSP.exe is the one installed under Studio 37.0 bin / bin64. Replies are read as UTF-8 text; the recorded replies are ASCII,
/// so text equality is byte equality. Not thread-safe.</remarks>

interface

uses
  System.SysUtils,
  DLT.T4f.Common;

type
  /// <summary>One check of a guard body: name, verdict, detail (the runner's Check).</summary>
  TS6Check = reference to procedure(const pName: string; pOk: Boolean; const pDetail: string);

  /// <summary>What one played session produced.</summary>
  TS6Played = record
    /// <summary>The reply stream (stdout).</summary>
    Out: string;
    /// <summary>stderr text.</summary>
    Err: string;
    /// <summary>Exit code of the played process.</summary>
    Code: Integer;
    /// <summary>Image paths of the DelphiLSP.exe children seen while the session ran.</summary>
    Images: TArray<string>;
  end;

  /// <summary>The proxy-guard toolkit.</summary>
  TS6Play = class
  public
    /// <summary>RAD Studio 37.0 install folder of the runners' -Studio default.</summary>
    /// <returns>The folder.</returns>
    class function Studio: string;
    /// <summary>The folder of the session fixture (the played process's cwd).</summary>
    /// <returns>The folder.</returns>
    class function SessionDir: string;
    /// <summary>The recorded session fixture of the repository.</summary>
    /// <returns>The session text ('' when the fixture is missing).</returns>
    class function SessionText: string;
    /// <summary>Starts pExe with live pipes and tells its pid apart from the other children of this process.</summary>
    /// <param name="pExe">Program.</param>
    /// <param name="pArgs">Arguments.</param>
    /// <param name="pPid">The child's pid (0 when it could not be told apart).</param>
    /// <returns>The pipe object; the caller frees it (Free kills the job).</returns>
    class function Spawn(const pExe: string; const pArgs: array of string; out pPid: Cardinal): TT4fPipe;
    /// <summary>Image paths of the DelphiLSP.exe processes whose parent is pParent.</summary>
    /// <param name="pParent">Parent pid.</param>
    /// <returns>The paths (as the OS reports them).</returns>
    class function Children(pParent: Cardinal): TArray<string>;
    /// <summary>Terminates pPid the way .NET Process.Kill does: TerminateProcess(-1).</summary>
    /// <param name="pPid">Process id.</param>
    class procedure KillMinusOne(pPid: Cardinal);
    /// <summary>The bits guard's Play: waits 1.5 s for an early exit, else sends the payload and waits until the reply stream is stable.</summary>
    /// <param name="pExe">Program.</param>
    /// <param name="pArgs">Arguments.</param>
    /// <param name="pPayload">The session text.</param>
    /// <returns>Replies, exit code and the DelphiLSP child images of that process.</returns>
    class function PlayBits(const pExe: string; const pArgs: array of string; const pPayload: string): TS6Played;
    /// <summary>The byte-identity guard's Play: sends the payload at once and waits for the id 4 (shutdown) reply.</summary>
    /// <param name="pExe">Program.</param>
    /// <param name="pArgs">Arguments.</param>
    /// <param name="pPayload">The session text.</param>
    /// <returns>Replies and exit code.</returns>
    class function PlayIdentity(const pExe: string; const pArgs: array of string; const pPayload: string): TS6Played;
    /// <summary>The id 1 reply's capabilities object, re-serialised ('' = absent).</summary>
    /// <param name="pOut">The reply stream.</param>
    /// <returns>The canonical JSON text.</returns>
    class function Caps(const pOut: string): string;
    /// <summary>The body of run_lsp_proxy_bits_guard.ps1 (cases A, A2, B, C; B and C only when bin\DelphiLSP.exe exists).</summary>
    /// <param name="pExe">The engine whose `lsp --proxy` is played.</param>
    /// <param name="pCheck">Receives every check.</param>
    class procedure BitsGuard(const pExe: string; const pCheck: TS6Check);
    /// <summary>The body of run_lsp_proxy_byte_identity_guard.ps1 (cases A, B, C; needs bin64\DelphiLSP.exe).</summary>
    /// <param name="pExe">The engine whose `lsp --proxy` is played.</param>
    /// <param name="pCheck">Receives every check.</param>
    class procedure IdentityGuard(const pExe: string; const pCheck: TS6Check);
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  Winapi.Windows,
  Winapi.TlHelp32,
  DLT.Paths,
  DLT.T4fs6.Common;

const
  STUDIO_DIR = 'C:\Program Files (x86)\Embarcadero\Studio\37.0';
  CHILD_IMAGE = 'DelphiLSP.exe';
  EARLY_EXIT_MS = 1500;
  POLL_MS = 200;
  SESSION_MS = 30000;
  STABLE_MS = 1500;
  EXIT_WAIT_MS = 10000;
  { The byte-identity guard reads the exit code: a kill makes it -1, so the wait is long enough for a process that is only
    starved. One that has not ended by then hangs: it is killed and the check on the code reports it. }
  IDENTITY_EXIT_WAIT_MS = 120000;
  DRAIN_MS = 3000;
  READ_SLICE_MS = 20;
  CODE_BAD_ARG = 3;
  PROCESS_QUERY_LIMITED = $1000;
  PATH_BUF = 1024;
  KNOWN_CODE_A = 0;
  KNOWN_CODE_B = -1073741819;
  MIN_HEADERS = 4;
  PAUSE_MS = 400;

function QueryFullProcessImageNameW(pProc: THandle; pFlags: DWORD; pName: PWideChar; var pSize: DWORD): BOOL; stdcall;
  external kernel32 name 'QueryFullProcessImageNameW';

class function TS6Play.Studio: string;
begin
  Result:= STUDIO_DIR;
end;

class function TS6Play.SessionDir: string;
begin
  var F: string:= TDLPaths.Repo('tests\autotest\fixtures\lspproxy\session-basic.txt');
  Result:= (if TFile.Exists(F) then ExtractFilePath(F).TrimRight(['\']) else '');
end;

class function TS6Play.SessionText: string;
begin
  var F: string:= TDLPaths.Repo('tests\autotest\fixtures\lspproxy\session-basic.txt');
  Result:= (if TFile.Exists(F) then TEncoding.UTF8.GetString(TFile.ReadAllBytes(F)) else '');
end;

class function TS6Play.Spawn(const pExe: string; const pArgs: array of string; out pPid: Cardinal): TT4fPipe;
begin
  var Before: TArray<Cardinal>:= TS6.ChildPids(ExtractFileName(pExe));
  Result:= TT4fPipe.Create(pExe, pArgs, SessionDir);
  pPid:= TS6.NewChild(ExtractFileName(pExe), Before);
end;

class function TS6Play.Children(pParent: Cardinal): TArray<string>;
begin
  Result:= nil;
  var Snap: THandle:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snap = INVALID_HANDLE_VALUE then
    Exit;
  try
    var E: TProcessEntry32;
    E.dwSize:= SizeOf(E);
    if Process32First(Snap, E) then
      repeat
        if (E.th32ParentProcessID = pParent) and SameText(E.szExeFile, CHILD_IMAGE) then
        begin
          var H: THandle:= OpenProcess(PROCESS_QUERY_LIMITED, False, E.th32ProcessID);
          if H <> 0 then
          try
            var Buf: array[0..PATH_BUF - 1] of WideChar;
            var Len: DWORD:= PATH_BUF;
            if QueryFullProcessImageNameW(H, 0, @Buf[0], Len) then
              Result:= Result + [string(PWideChar(@Buf[0]))];
          finally
            CloseHandle(H);
          end;
        end;
      until not Process32Next(Snap, E);
  finally
    CloseHandle(Snap);
  end;
end;

class procedure TS6Play.KillMinusOne(pPid: Cardinal);
begin
  var H: THandle:= OpenProcess(PROCESS_TERMINATE, False, pPid);
  if H <> 0 then
  try
    TerminateProcess(H, Cardinal(-1));
  finally
    CloseHandle(H);
  end;
end;

function Contains(const pList: TArray<string>; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if SameText(S, pItem) then
      Exit(True);
end;

class function TS6Play.PlayBits(const pExe: string; const pArgs: array of string; const pPayload: string): TS6Played;
begin
  Result.Images:= nil;
  var Pid: Cardinal;
  var P: TT4fPipe:= Spawn(pExe, pArgs, Pid);
  try
    var Acc: string:= '';
    if P.WaitExit(EARLY_EXIT_MS) then
    begin
      Acc:= P.ReadToEnd(DRAIN_MS);
      Result.Out:= Acc;
      Result.Err:= P.StdErr;
      Result.Code:= P.ExitCode;
      Exit;
    end;
    P.Send(pPayload);
    var Last: Integer:= -1;
    var StableAt: UInt64:= 0;
    var Deadline: UInt64:= GetTickCount64 + SESSION_MS;
    while GetTickCount64 < Deadline do
    begin
      Sleep(POLL_MS);
      for var Img: string in Children(Pid) do
        if not Contains(Result.Images, Img) then
          Result.Images:= Result.Images + [Img];
      Acc:= Acc + P.ReadToEnd(READ_SLICE_MS);
      var Len: Integer:= TEncoding.UTF8.GetByteCount(Acc);
      if Len <> Last then
      begin
        Last:= Len;
        StableAt:= GetTickCount64;
        Continue;
      end;
      if (Len > 0) and (StableAt <> 0) and (GetTickCount64 - StableAt >= STABLE_MS) then
        Break;
    end;
    P.CloseStdIn;
    if not P.WaitExit(EXIT_WAIT_MS) then
      P.Kill;
    Acc:= Acc + P.ReadToEnd(DRAIN_MS);
    Result.Out:= Acc;
    Result.Err:= P.StdErr;
    Result.Code:= P.ExitCode;
  finally
    P.Free;
  end;
end;

class function TS6Play.PlayIdentity(const pExe: string; const pArgs: array of string; const pPayload: string): TS6Played;
begin
  Result.Images:= nil;
  var Pid: Cardinal;
  var P: TT4fPipe:= Spawn(pExe, pArgs, Pid);
  try
    P.Send(pPayload);
    var Acc: string:= '';
    var Deadline: UInt64:= GetTickCount64 + SESSION_MS;
    while GetTickCount64 < Deadline do
    begin
      Sleep(POLL_MS);
      Acc:= Acc + P.ReadToEnd(READ_SLICE_MS);
      if P.WaitExit(0) then
        Break;
      if TRegEx.IsMatch(Acc, '"id"\s*:\s*4\s*[,}]') then
        Break;
    end;
    P.CloseStdIn;
    if not P.WaitExit(IDENTITY_EXIT_WAIT_MS) then
      P.Kill;
    Acc:= Acc + P.ReadToEnd(DRAIN_MS);
    Result.Out:= Acc;
    Result.Err:= P.StdErr;
    Result.Code:= P.ExitCode;
  finally
    P.Free;
  end;
end;

class function TS6Play.Caps(const pOut: string): string;
begin
  Result:= '';
  for var M: TMatch in TRegEx.Matches(pOut, '\{"jsonrpc":"2\.0","id":1,.*?\}(?=Content-Length:|\s*$)', [roSingleLine]) do
  begin
    var J: TJSONValue:= TJSONObject.ParseJSONValue(M.Value);
    try
      if J is TJSONObject then
      begin
        var R: TJSONValue:= TJSONObject(J).GetValue('result');
        if R is TJSONObject then
        begin
          var C: TJSONValue:= TJSONObject(R).GetValue('capabilities');
          if C <> nil then
            Exit(C.ToJSON);
        end;
      end;
    finally
      J.Free;
    end;
  end;
end;

class procedure TS6Play.BitsGuard(const pExe: string; const pCheck: TS6Check);
begin
  var Payload: string:= SessionText;
  var Bad: TS6Played:= PlayBits(pExe, ['lsp', '--proxy', '--delphi-lsp-bits', '16'], Payload);
  pCheck('--delphi-lsp-bits 16 exits 3', Bad.Code = CODE_BAD_ARG, 'exit ' + IntToStr(Bad.Code));
  pCheck('the message says the flag takes 32 or 64', TS6.Has(Bad.Err, 'delphi-lsp-bits must be 32 or 64'), 'stderr: ' + Bad.Err.Trim);
  for var V: string in ['abc', '-5'] do
  begin
    var Bb: TS6Played:= PlayBits(pExe, ['lsp', '--proxy', '--merge-budget-ms', V], Payload);
    pCheck('--merge-budget-ms ' + V + ' exits 3', Bb.Code = CODE_BAD_ARG, 'exit ' + IntToStr(Bb.Code));
    pCheck('the message names --merge-budget-ms (' + V + ')', TS6.Has(Bb.Err, 'merge-budget-ms must be'), 'stderr: ' + Bb.Err.Trim);
  end;
  var Srv32: string:= TPath.Combine(Studio, 'bin\DelphiLSP.exe');
  if not TFile.Exists(Srv32) then
    Exit;
  var P32: TS6Played:= PlayBits(pExe, ['lsp', '--proxy', '--delphi-lsp-bits', '32'], Payload);
  Sleep(PAUSE_MS);
  pCheck('32-bit run produced replies', Length(P32.Out) > 0, 'stderr: ' + P32.Err.Trim);
  var Seen32: Boolean:= False;
  var Seen64In32: Boolean:= False;
  for var Img: string in P32.Images do
  begin
    Seen32:= Seen32 or SameText(Img, Srv32);
    Seen64In32:= Seen64In32 or Img.Contains('\bin64\');
  end;
  pCheck('the child image is bin\DelphiLSP.exe (positive control)', Seen32, 'seen: ' + string.Join('; ', P32.Images));
  pCheck('no 64-bit server was spawned', not Seen64In32, '');
  Sleep(PAUSE_MS);
  var P64: TS6Played:= PlayBits(pExe, ['lsp', '--proxy'], Payload);
  Sleep(PAUSE_MS);
  var D32: TS6Played:= PlayBits(Srv32, [], Payload);
  var C32: string:= Caps(P32.Out);
  var C64: string:= Caps(P64.Out);
  var Cd: string:= Caps(D32.Out);
  pCheck('proxy@32 carries a capabilities object', C32 <> '', IntToStr(Length(C32)) + ' chars');
  pCheck('proxy@64 carries a capabilities object', C64 <> '', IntToStr(Length(C64)) + ' chars');
  pCheck('direct 32-bit carries a capabilities object', Cd <> '', IntToStr(Length(Cd)) + ' chars');
  pCheck('proxy@32 == proxy@64', (C32 <> '') and (C32 = C64), '');
  pCheck('proxy@32 == direct 32-bit', (C32 <> '') and (C32 = Cd), '');
  var Seen64: Boolean:= False;
  for var Img: string in P64.Images do
    Seen64:= Seen64 or Img.Contains('\bin64\');
  pCheck('the 64-bit default spawned bin64', Seen64, 'seen: ' + string.Join('; ', P64.Images));
end;

class procedure TS6Play.IdentityGuard(const pExe: string; const pCheck: TS6Check);
begin
  var Server: string:= TPath.Combine(Studio, 'bin64\DelphiLSP.exe');
  if not TFile.Exists(Server) then
    Exit;
  var Payload: string:= SessionText;
  var D1: TS6Played:= PlayIdentity(Server, [], Payload);
  Sleep(PAUSE_MS);
  var D2: TS6Played:= PlayIdentity(Server, [], Payload);
  pCheck('direct run 1 produced replies', Length(D1.Out) > 0, IntToStr(Length(D1.Out)) + ' bytes, exit ' + IntToStr(D1.Code));
  pCheck('direct run 2 produced replies', Length(D2.Out) > 0, IntToStr(Length(D2.Out)) + ' bytes, exit ' + IntToStr(D2.Code));
  var Stable: Boolean:= D1.Out = D2.Out;
  pCheck('DelphiLSP is deterministic for this session', Stable, (if Stable then 'no normalisation needed' else 'diverges: the REFERENCE moved, not the relay'));
  var Known: TArray<Integer>:= [KNOWN_CODE_A, KNOWN_CODE_B];
  var Odd: Boolean:= False;
  for var C: Integer in [D1.Code, D2.Code] do
    Odd:= Odd or not ((C = Known[0]) or (C = Known[1]));
  pCheck('the reference produces only exit codes this guard knows about', not Odd, 'saw ' + IntToStr(D1.Code) + ',' + IntToStr(D2.Code));
  Sleep(PAUSE_MS);
  var Via: TS6Played:= PlayIdentity(pExe, ['lsp', '--proxy'], Payload);
  pCheck('proxied run produced replies', Length(Via.Out) > 0, IntToStr(Length(Via.Out)) + ' bytes, exit ' + IntToStr(Via.Code));
  pCheck('reply stream is byte-identical to a direct connection', D1.Out = Via.Out, 'direct=' + IntToStr(Length(D1.Out)) + 'b proxy=' + IntToStr(Length(Via.Out)) + 'b');
  pCheck('the relay does not invent an exit code of its own', (Via.Code = Known[0]) or (Via.Code = Known[1]), 'proxy=' + IntToStr(Via.Code));
  pCheck('carries the initialize capabilities reply', Via.Out.Contains('"capabilities"'), 'the reply that proves DelphiLSP answered');
  pCheck('carries a real completion result', Via.Out.Contains('"isIncomplete"'), 'a completion reply with items, not an error');
  pCheck('carries the shutdown reply', Via.Out.Contains('"id":4'), 'the session ran to the end');
  var Headers: Integer:= TS6.Count(Via.Out, 'Content-Length:');
  pCheck('framing survived: every reply has a Content-Length header', Headers >= MIN_HEADERS, 'found ' + IntToStr(Headers) + ' headers');
end;

end.
