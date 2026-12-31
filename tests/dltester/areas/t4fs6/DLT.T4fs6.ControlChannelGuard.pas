unit DLT.T4fs6.ControlChannelGuard;

/// <summary>Twin of run_control_channel_guard.ps1 (docs\PLAN-maintenance-shutdown-channel.md, session 93 W3): an engine in `lsp` mode listens on a
/// per-user, per-session NAMED PIPE with an explicit DACL and `drag-lint shutdown` can ask it to stand down (close every store, reply, exit 0, leave
/// NO -wal / -shm sidecar). L: the engine answers initialize and its pipe is enumerable; N1: the pipe name carries THIS user's SID and logon session;
/// N2: the DACL grants exactly one trustee (this user) and no Everyone / Users / Authenticated Users, with a positive control that the same reader
/// sees an Everyone ACE; T: no TCP listener and no socket API in the unit's source; U: a stray message is answered `unknown`; G: `serve` creates no
/// pipe; D: --dry-run lists and changes nothing; K: a KILLED reader leaves -shm (control for S5); S: graceful stand-down (exit 0, no sidecar, md5
/// unchanged, audit names the asking pid); B: a busy engine answers `busy` and stays unchanged; F1/F2: --force only after a refusal, loudly; H, H-S,
/// H-P: a host hanging in its store close gets `stand-down started but not finished` after the grace.</summary>
/// <remarks>104 tests, check for check with the runner. The W / W-P / ST sections (index and lint-all stand-down with exit code 4, build\stage-engine.ps1 and
/// the installer script) are DLT.T4fs6.ControlWide. Live stdio over TS6Live / TT4fPipe on private-engine children whose
/// pids come from the Toolhelp diff of this process's children; the named pipe client, DACL reader and netstat parse are native. The B arm sends a
/// 9000-procedure unit; every engine is killed in the finally. Category t4fs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_control_channel_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs6')]
  TDLT4fs6ControlChannelGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ControlChannelGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Math,
  System.Hash,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common,
  DLT.T4fs6.Common,
  DLT.T4fs6.ControlWide;

const
  ID_V1 = 'V1 fixture index exits 0';
  ID_V2 = 'V2 fixture is populated and WAL';
  ID_L1 = 'L1 engine A answered initialize over stdio (it is SERVING, not merely started)';
  ID_L2 = 'L2 engine A announced its control pipe on stderr';
  ID_L3 = 'L3 the announced pipe is enumerable in \\.\pipe (it is LISTENING)';
  ID_N1 = 'N1 pipe name = drag-lint-ctl-<this SID>-s<this session>-p<pid>';
  ID_N2A = 'N2a the DACL has exactly ONE allow ACE';
  ID_N2B = 'N2b that ACE names THIS user''s SID';
  ID_N2C = 'N2c the DACL names no Everyone / Users / Authenticated Users / NULL';
  ID_N2P = 'N2 POSITIVE CONTROL: the DACL reader reports an Everyone ACE on a pipe that has one';
  ID_T1 = 'T1 engine A owns NO listening TCP socket';
  ID_T2 = 'T2 the control-channel unit exists';
  ID_T3 = 'T3 the unit names no socket API';
  ID_T3P = 'T3 POSITIVE CONTROL: the scan sees a planted listen(';
  ID_T4 = 'T4 the unit builds its DACL from an explicit SDDL naming one trustee';
  ID_T5 = 'T5 CreateNamedPipe is handed the security attributes, not nil';
  ID_T6 = 'T6 the lsp-only gate function exists and is consulted from the CLI (ONE named place)';
  ID_U1 = 'U1 reply is unknown<TAB>pid';
  ID_U2 = 'U2 engine A still running after the stray message';
  ID_U3 = 'U3 engine A still answers hover (a stray message stopped nothing)';
  ID_U4 = 'U4 status names pid and the db it holds';
  ID_G0 = 'G0 the serve engine is running (fixture alive)';
  ID_G1 = 'G1 no control pipe exists for the serve engine';
  ID_D1 = 'D1 verb exits 0';
  ID_D2 = 'D2 dry run lists engine A by pid';
  ID_D2B = 'D2b dry run labels engine A (an lsp) as lsp -- positive control of the role column';
  ID_D3 = 'D3 dry run lists the db engine A holds';
  ID_D4 = 'D4 dry run does NOT list the serve engine';
  ID_D5 = 'D5 dry run says it changed nothing';
  ID_D6 = 'D6 engine A still running after the dry run';
  ID_D7 = 'D7 engine A db md5 unchanged';
  ID_D8 = 'D8 --db <other> selects nothing: engine A is NOT listed for a db it does not hold';
  ID_K1 = 'K1 engine K answered initialize';
  ID_K2 = 'K2 after TerminateProcess a sidecar remains (so S3 below can fail)';
  ID_S1 = 'S1 verb exits 0';
  ID_S2 = 'S2 verb reports engine A exiting and exited';
  ID_S3 = 'S3 engine A process exited';
  ID_S4 = 'S4 engine A exit code 0';
  ID_S5 = 'S5 no -wal / -shm sidecar left behind (the difference from a kill)';
  ID_S6 = 'S6 db md5 unchanged';
  ID_S7 = 'S7 audit line on the engine''s stderr names the ASKING pid (the verb''s process)';
  ID_S8 = 'S8 the audit file gained a line naming engine A';
  ID_S9 = 'S9 the pipe is gone with the process';
  ID_S10 = 'S10 the serve engine was left alone by --db';
  ID_B0 = 'B0 engine B answered initialize';
  ID_B1 = 'B1 reply is busy<TAB>pid<TAB>textDocument/didOpen';
  ID_B2 = 'B2 engine B still running after the refusal';
  ID_B3 = 'B3 engine B finished the request it was busy with (diagnostics published)';
  ID_B4 = 'B4 db md5 unchanged after the refusal';
  ID_B5 = 'B5 stderr records the refusal with the reason';
  ID_F10 = 'F1-0 engine B answers hover after its busy spell (fixture alive)';
  ID_F11 = 'F1-1 verb exits 0';
  ID_F12 = 'F1-2 no ESCALATING line -- graceful path taken first';
  ID_F13 = 'F1-3 engine B exited 0';
  ID_F14 = 'F1-4 no sidecar';
  ID_F20 = 'F2-0 engine F answered initialize';
  ID_F21 = 'F2-1 without --force: verb reports BUSY and exits 1';
  ID_F22 = 'F2-2 without --force: engine F still running';
  ID_F23 = 'F2-3 with --force: says ESCALATING (loudly, naming the refusal)';
  ID_F24 = 'F2-4 with --force: engine F is gone';
  ID_F25 = 'F2-5 the escalation was AFTER a graceful attempt (BUSY reported first in the same output)';
  ID_H0 = 'H0 engine H answered initialize';
  ID_H1 = 'H1 reply is busy<TAB>pid<TAB>stand-down started but not finished';
  ID_H2 = 'H2 the reply came after the grace and before the hang ended (1500 <= ms < 7000)';
  ID_H3 = 'H3 stderr audits the unfinished stand-down';
  ID_H4 = 'H4 engine H still exits once its store close returns';
  ID_HS0 = 'H-S0 engine HS answered initialize';
  ID_HS1 = 'H-S1 reply is the busy "not finished" answer';
  ID_HS2 = 'H-S2 engine HS exited promptly after its 3 s store close (< 8500 ms from the request; measured 6.1 s fixed, 11.2 s with the 5 s reply join)';
  ID_HS3 = 'H-S3 the audit names the grace in ms, not 0 s';
  ID_HP0 = 'H-P0 engine HP answered initialize';
  ID_HP1 = 'H-P1 reply is exiting<TAB>pid...';
  ID_HP2 = 'H-P2 the hang seam is live: the reply waited for it (>= 1000 ms)';
  ID_HP3 = 'H-P3 engine HP exited 0';
  ID_HP4 = 'H-P4 NEGATIVE CONTROL for H3: the exiting path writes no unfinished-stand-down audit';
  WAIT_SCALE = 3;
  BUSY_PROCS = 9000;
  CTL_TIMEOUT_MS = 10000;
  VERB_MS = 120000;
  VERB_SLICE_MS = 50;
  INIT_MS = 15000;
  EXIT_MS = 15000;
  PUB_MS = 300000;
  HOVER_MS = 8000;
  MIN_DB_BYTES = 4096;
  GRACE_LOW_MS = 1500;
  HANG_HIGH_MS = 7000;
  HS_PROMPT_MS = 8500;
  HP_MIN_MS = 1000;
  STATUS_FIELDS = 5;
  PROJ_TEXT = 'unit ProjUnit;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TProjectThing = class'#13#10'  public'#13#10'    procedure ProjectOwnMethod(ACount: Integer);'#13#10 +
    '  end;'#13#10#13#10'procedure DriveProject;'#13#10#13#10'implementation'#13#10#13#10'procedure TProjectThing.ProjectOwnMethod(ACount: Integer);'#13#10'begin'#13#10'end;'#13#10#13#10 +
    'procedure DriveProject;'#13#10'var'#13#10'  PThing: TProjectThing;'#13#10'begin'#13#10'  PThing := TProjectThing.Create;'#13#10'  PThing.ProjectOwnMethod(1);'#13#10'end;'#13#10#13#10'end.'#13#10;
  UNIT_PAS = 'src\core\DRagLint.Core.ControlChannel.pas';
  SOCK_RX = '(?i)\b(WinSock|WSAStartup|socket\(|bind\(|listen\(|accept\(|Indy|IdTCP)';
  AUDIT_RX = 'control channel:.*read cancelled but the host has not closed its stores';
  SE_KERNEL_OBJECT = 6;
  DACL_SECURITY_INFORMATION = 4;
  SDDL_REVISION_1 = 1;

function GetSecurityInfo(pHandle: THandle; pObjectType, pInfo: DWORD; pOwner, pGroup, pDacl, pSacl: Pointer; var pSd: Pointer): DWORD; stdcall;
  external 'advapi32.dll' name 'GetSecurityInfo';
function ConvertSdToStringSd(pSd: Pointer; pRev, pInfo: DWORD; var pStr: PWideChar; pLen: PDWORD): BOOL; stdcall;
  external 'advapi32.dll' name 'ConvertSecurityDescriptorToStringSecurityDescriptorW';
function ConvertStringSdToSd(pStr: PWideChar; pRev: DWORD; var pSd: Pointer; pLen: PDWORD): BOOL; stdcall;
  external 'advapi32.dll' name 'ConvertStringSecurityDescriptorToSecurityDescriptorW';
function ConvertSidToStr(pSid: Pointer; var pStr: PWideChar): BOOL; stdcall; external 'advapi32.dll' name 'ConvertSidToStringSidW';
function ProcIdToSession(pPid: DWORD; var pSession: DWORD): BOOL; stdcall; external kernel32 name 'ProcessIdToSessionId';

type
  /// <summary>One engine child plus its fixture facts.</summary>
  TEng = class
  public
    Live: TS6Live;
    Init: Boolean;
    Leaf: string;
    destructor Destroy; override;
  end;

  /// <summary>The shared run state of the twin: the runner script's sections in runner order.</summary>
  TRun = class  // dl:ok high-response@faac -- REVIEWED 2026-12-08 DTEST4F: one run state shared by the sections of the runner script, in runner order; splitting it would scatter the engines and fixture facts the later sections read
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FSid: string;
    FSession: string;
    FUri: string;
    FDeclLine: Integer;
    FDeclCol: Integer;
    FBigUri: string;
    FBigText: string;
    FPristine: string;
    FEngs: TArray<TEng>;
    FA: TEng;
    FBsrv: TEng;
    FBz: TEng;
    FC1: string;
    FC2: string;
    FC4: string;
    FMd5C1: string;
    FLeafA: string;
    function Copy(const pName: string): string;
    function StartLsp(const pDb: string; const pSeams: array of string): TEng;
    function Own(pE: TEng): TEng;
    function Leaf(pE: TEng; pMs: Integer): string;
    function Hover(pE: TEng; pId: Integer): Boolean;
    function Verb(const pArgs: array of string): TS6Verb;
    procedure OpenBig(pE: TEng);
    procedure Served(pE: TEng);
    procedure Header;
    procedure Pipes;
    procedure Serve;
    procedure DryRun;
    procedure Killed;
    procedure Stand;
    procedure Busy;
    procedure Force;
    procedure Hang;
  public
    constructor Create(pRec: TC4Rec);
    destructor Destroy; override;
    procedure Go;
  end;

destructor TEng.Destroy;
begin
  Live.Free;
  inherited Destroy;
end;

function PipeExists(const pLeaf: string): Boolean;
begin
  Result:= WaitNamedPipe(PChar('\\.\pipe\' + pLeaf), 0);
  if not Result then
    Result:= GetLastError = ERROR_PIPE_BUSY;
end;

/// <summary>The runners' Send-Ctl: connects to the pipe, writes pMsg + LF, reads until LF; 'ERROR: ...' on failure.</summary>
function SendCtl(const pLeaf, pMsg: string; pTimeoutMs: Cardinal): string;
begin
  var Path: string:= '\\.\pipe\' + pLeaf;
  var Deadline: UInt64:= GetTickCount64 + pTimeoutMs;
  var H: THandle;
  repeat
    H:= CreateFile(PChar(Path), GENERIC_READ or GENERIC_WRITE, 0, nil, OPEN_EXISTING, 0, 0);
    if H <> INVALID_HANDLE_VALUE then
      Break;
    if GetLastError = ERROR_PIPE_BUSY then
      WaitNamedPipe(PChar(Path), 500)  // dl:ok large-magic-number@6ae1, magic-literal@6ae1 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    else
      Sleep(50);  // dl:ok magic-literal@900a -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  until GetTickCount64 > Deadline;
  if H = INVALID_HANDLE_VALUE then
    Exit('ERROR: connect failed ' + IntToStr(GetLastError));
  try
    var Bytes: TBytes:= TEncoding.UTF8.GetBytes(pMsg + #10);
    var Written: DWORD;
    if not WriteFile(H, Bytes[0], Length(Bytes), Written, nil) then
      Exit('ERROR: write failed ' + IntToStr(GetLastError));
    var Acc: TBytes:= nil;
    var Buf: array[0..4095] of Byte;
    while GetTickCount64 < Deadline + pTimeoutMs do
    begin
      var Avail: DWORD:= 0;
      if not PeekNamedPipe(H, nil, 0, nil, @Avail, nil) then
        Break;
      if Avail = 0 then
      begin
        Sleep(10);  // dl:ok magic-literal@5169 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
        Continue;
      end;
      var Got: DWORD:= 0;
      if not ReadFile(H, Buf, SizeOf(Buf), Got, nil) or (Got = 0) then
        Break;
      SetLength(Acc, Length(Acc) + Integer(Got));
      Move(Buf[0], Acc[Length(Acc) - Integer(Got)], Got);
      if Buf[Got - 1] = 10 then  // dl:ok magic-literal@a29a -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
        Break;
    end;
    Result:= TEncoding.UTF8.GetString(Acc).TrimRight([#13, #10]);
  finally
    CloseHandle(H);
  end;
end;

/// <summary>The runners' PipeAclProbe.Sddl: the DACL of a pipe as an SDDL string.</summary>
function Sddl(const pPipePath: string): string;
begin
  var H: THandle:= CreateFile(PChar(pPipePath), GENERIC_READ or GENERIC_WRITE or READ_CONTROL, 0, nil, OPEN_EXISTING, 0, 0);
  if H = INVALID_HANDLE_VALUE then
    Exit('ERROR: open failed ' + IntToStr(GetLastError));
  try
    var Sd: Pointer:= nil;
    var Rc: DWORD:= GetSecurityInfo(H, SE_KERNEL_OBJECT, DACL_SECURITY_INFORMATION, nil, nil, nil, nil, Sd);
    if Rc <> 0 then
      Exit('ERROR: GetSecurityInfo ' + IntToStr(Rc));
    var S: PWideChar:= nil;
    if ConvertSdToStringSd(Sd, SDDL_REVISION_1, DACL_SECURITY_INFORMATION, S, nil) then
    begin
      Result:= S;
      LocalFree(HLOCAL(S));
    end
    else
      Result:= 'ERROR: convert ' + IntToStr(GetLastError);
    LocalFree(HLOCAL(Sd));
  finally
    CloseHandle(H);
  end;
end;

function UserSid: string;
begin
  Result:= '';
  var Tok: THandle;
  if not OpenProcessToken(GetCurrentProcess, TOKEN_QUERY, Tok) then
    Exit;
  try
    var Need: DWORD:= 0;
    GetTokenInformation(Tok, TokenUser, nil, 0, Need);
    var Buf: TBytes;
    SetLength(Buf, Need);
    if GetTokenInformation(Tok, TokenUser, @Buf[0], Need, Need) then
    begin
      var S: PWideChar:= nil;
      if ConvertSidToStr(PTokenUser(@Buf[0]).User.Sid, S) then
      begin
        Result:= S;
        LocalFree(HLOCAL(S));
      end;
    end;
  finally
    CloseHandle(Tok);
  end;
end;

/// <summary>A pipe this test creates with an Everyone ACE (the N2 positive control); returns its SDDL as the reader sees it.</summary>
function EveryonePipeSddl: string;
begin
  var Sd: Pointer:= nil;
  if not ConvertStringSdToSd('D:(A;;GA;;;WD)', SDDL_REVISION_1, Sd, nil) then
    Exit('ERROR: sddl ' + IntToStr(GetLastError));
  try
    var Sa: TSecurityAttributes;
    Sa.nLength:= SizeOf(Sa);
    Sa.lpSecurityDescriptor:= Sd;
    Sa.bInheritHandle:= False;
    var Leaf: string:= '\\.\pipe\zz-t4fs6-ctl-' + GetCurrentProcessId.ToString + '-' + GetTickCount64.ToString;
    var H: THandle:= CreateNamedPipe(PChar(Leaf), PIPE_ACCESS_DUPLEX, PIPE_TYPE_BYTE or PIPE_WAIT, 1, 0, 0, 0, @Sa);
    if H = INVALID_HANDLE_VALUE then
      Exit('ERROR: CreateNamedPipe ' + IntToStr(GetLastError));
    try
      Result:= Sddl(Leaf);
    finally
      CloseHandle(H);
    end;
  finally
    LocalFree(HLOCAL(Sd));
  end;
end;

function Md5(const pPath: string): string;
begin
  var S: TFileStream:= TFileStream.Create(pPath, fmOpenRead or fmShareDenyNone);
  try
    Result:= THashMD5.GetHashString(S);
  finally
    S.Free;
  end;
end;

function Sidecars(const pDb: string): string;
begin
  Result:= '';
  for var S: string in ['-wal', '-shm'] do
    if TFile.Exists(pDb + S) then
      Result:= Result + (if Result = '' then '' else ',') + S;
end;

function TcpListeners(pPid: Cardinal): Integer;
begin
  Result:= 0;
  var R: TDLProcResult:= TDLProcess.Run('netstat.exe', ['-ano', '-p', 'TCP'], '', EXIT_MS * 4);  // dl:ok magic-literal@a7d4 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  for var L: string in R.StdOut.Split([#10]) do
    if L.Contains('LISTENING') and L.TrimRight.EndsWith(' ' + IntToStr(pPid)) then
      Inc(Result);
end;

function AuditLines(const pFile: string): TArray<string>;
begin
  Result:= nil;
  if not TFile.Exists(pFile) then
    Exit;
  var S: TFileStream:= TFileStream.Create(pFile, fmOpenRead or fmShareDenyNone);
  try
    var R: TStreamReader:= TStreamReader.Create(S, TEncoding.UTF8);
    try
      var T: string:= R.ReadToEnd;
      Result:= T.Replace(#13#10, #10).Split([#10], TStringSplitOptions.ExcludeEmpty);
    finally
      R.Free;
    end;
  finally
    S.Free;
  end;
end;

/// <summary>The runners' WaitUntil: polls pPred every 40 ms; the allowance is multiplied by WAIT_SCALE (a loaded box) and the predicate's LAST value is returned.</summary>
function WaitUntil(const pPred: TFunc<Boolean>; pMs: Integer): Boolean;
begin
  var Deadline: UInt64:= GetTickCount64 + UInt64(pMs) * WAIT_SCALE;
  repeat
    if pPred() then
      Exit(True);
    Sleep(40);  // dl:ok large-magic-number@c564, magic-literal@c564 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  until GetTickCount64 > Deadline;
  Result:= pPred();
end;

/// <summary>True once engine pE has exited (its stdout is drained meanwhile), within pMs.</summary>
function Exited(pE: TEng; pMs: Integer): Boolean;
begin
  Result:= WaitUntil(function: Boolean
    begin
      pE.Live.Pump(20);  // dl:ok magic-literal@cd30 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      Result:= pE.Live.WaitExit(0);
    end, pMs);
end;

/// <summary>True once engine pE's stderr matches pRx, within pMs.</summary>
function ErrHas(pE: TEng; const pRx: string; pMs: Integer): Boolean;
begin
  Result:= WaitUntil(function: Boolean
    begin
      pE.Live.Pump(20);  // dl:ok magic-literal@cd30 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      Result:= TS6.Has(pE.Live.StdErr, pRx);
    end, pMs);
end;

function TRun.Copy(const pName: string): string;
begin
  Result:= TT4fDb.Guard(FFx.P(pName));
  TFile.Copy(FPristine, Result, True);
end;

function TRun.StartLsp(const pDb: string; const pSeams: array of string): TEng;
begin
  Result:= TEng.Create;
  Own(Result);
  var I: Integer:= 0;
  while I < Length(pSeams) do
  begin
    TS4.SetEnv(pSeams[I], pSeams[I + 1]);
    Inc(I, 2);
  end;
  try
    Result.Live:= TS6Live.Create(TS2.Exe, ['lsp', '--db', pDb], FFx.Work);
  finally
    I:= 0;
    while I < Length(pSeams) do
    begin
      TS4.SetEnv(pSeams[I], '');
      Inc(I, 2);
    end;
  end;
  var L: TS6Live:= Result.Live;
  L.Send(TT4fRpc.Msg(1, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}'));
  L.Send(TT4fRpc.Msg(0, 'initialized', '{}'));
  L.Send(TT4fRpc.Msg(0, 'textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(FUri) + ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(PROJ_TEXT) + '}}'));
  Result.Init:= L.WaitId(1, INIT_MS * WAIT_SCALE) >= 0;
end;

function TRun.Own(pE: TEng): TEng;
begin
  FEngs:= FEngs + [pE];
  Result:= pE;
end;

function TRun.Leaf(pE: TEng; pMs: Integer): string;
begin
  var Rx: string:= 'control channel listening on \\\\\.\\pipe\\(\S+)';
  WaitUntil(function: Boolean
    begin
      pE.Live.Pump(40);  // dl:ok large-magic-number@2b10, magic-literal@2b10 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      Result:= TS6.Has(pE.Live.StdErr, Rx);
    end, pMs);
  var M: TMatch:= TRegEx.Match(pE.Live.StdErr, Rx);
  Result:= (if M.Success then M.Groups[1].Value else '');
  pE.Leaf:= Result;
end;

function TRun.Hover(pE: TEng; pId: Integer): Boolean;
begin
  pE.Live.Send(TT4fRpc.Msg(pId, 'textDocument/hover', '{"textDocument":{"uri":' + TT4fRpc.JStr(FUri) + '},"position":' + TS6.PosJson(FDeclLine, FDeclCol) + '}'));
  Result:= WaitUntil(function: Boolean
    begin
      var I: Integer:= pE.Live.WaitId(pId, 40);  // dl:ok large-magic-number@c06a, magic-literal@c06a -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      Result:= (I >= 0) and pE.Live.Item(I).O.ToJSON.Contains('ProjectOwnMethod');
    end, HOVER_MS);
end;

function TRun.Verb(const pArgs: array of string): TS6Verb;
begin
  Result:= TS6Verb.Create(TS2.Exe, pArgs, FFx.Work);
  var Deadline: UInt64:= GetTickCount64 + VERB_MS;
  while (GetTickCount64 < Deadline) and not Result.Finish(VERB_SLICE_MS) do
    for var E: TEng in FEngs do
      if E.Live <> nil then
        E.Live.Pump(10);  // keep every engine's stdout drained: a full 4 KB pipe would stop the engine answering the control request  // dl:ok magic-literal@bc49 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
end;

procedure TRun.OpenBig(pE: TEng);
begin
  pE.Live.Send(TT4fRpc.Msg(0, 'textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(FBigUri) + ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(FBigText) + '}}'));
  Sleep(400);  // dl:ok large-magic-number@42f6, magic-literal@42f6 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
end;

procedure TRun.Served(pE: TEng);
begin
  WaitUntil(function: Boolean
    begin
      pE.Live.Pump(40);  // dl:ok large-magic-number@2b10, magic-literal@2b10 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      Result:= pE.Live.PubCount(FUri) > 0;
    end, INIT_MS);
end;

procedure TRun.Header;
begin
  FSid:= UserSid;
  var Sess: DWORD:= 0;
  ProcIdToSession(GetCurrentProcessId, Sess);
  FSession:= IntToStr(Sess);
  FFx.Put('projsrc\ProjUnit.pas', PROJ_TEXT);
  var Lines: TArray<string>:= PROJ_TEXT.Split([#13#10]);
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I].Contains('procedure TProjectThing.ProjectOwnMethod(') then
    begin
      FDeclLine:= I;
      FDeclCol:= Lines[I].IndexOf('.ProjectOwnMethod') + 3;  // dl:ok magic-literal@95f4 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    end;
  FUri:= TS4.Uri(FFx.P('projsrc\ProjUnit.pas'));
  FPristine:= TT4fDb.Guard(FFx.P('pristine.sqlite'));
  FRec.Add(ID_V1, TS2.Index(FFx, FFx.P('projsrc'), FPristine) = 0);
  FRec.Add(ID_V2, TFile.Exists(FPristine) and (TFile.GetSize(FPristine) > MIN_DB_BYTES));
  var SB: TStringBuilder:= TStringBuilder.Create;
  try
    SB.Append('unit BigUnit;'#13#10#13#10'interface'#13#10#13#10);
    for var I: Integer:= 0 to BUSY_PROCS - 1 do
      SB.Append('procedure BusyProc').Append(I).Append('(AValue: Integer);'#13#10);
    SB.Append(#13#10'implementation'#13#10#13#10);
    for var I: Integer:= 0 to BUSY_PROCS - 1 do
      SB.Append('procedure BusyProc').Append(I).Append('(AValue: Integer);'#13#10'var'#13#10'  LLocal: Integer;'#13#10'begin'#13#10'  LLocal := AValue * 2;'#13#10 +
        '  if LLocal > 10 then LLocal := LLocal - 1;'#13#10'end;'#13#10#13#10);
    SB.Append('end.'#13#10);
    FBigText:= SB.ToString;
  finally
    SB.Free;
  end;
  FFx.Put('projsrc\BigUnit.pas', FBigText);
  FBigUri:= TS4.Uri(FFx.P('projsrc\BigUnit.pas'));
end;

procedure TRun.Pipes;
begin
  var C1: string:= Copy('c1.sqlite');
  FC1:= C1;
  FMd5C1:= Md5(C1);
  var A: TEng:= StartLsp(C1, []);
  FA:= A;
  FRec.Add(ID_L1, A.Init, 'pid ' + IntToStr(A.Live.Pid));
  var LeafA: string:= Leaf(A, 5000);  // dl:ok large-magic-number@692e, magic-literal@692e -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  FLeafA:= LeafA;
  FRec.Add(ID_L2, LeafA <> '', LeafA);
  FRec.Add(ID_L3, (LeafA <> '') and PipeExists(LeafA));
  var Expected: string:= Format('drag-lint-ctl-%s-s%s-p%d', [FSid, FSession, A.Live.Pid]);
  FRec.Add(ID_N1, LeafA = Expected, 'expected ' + Expected + ' got ' + LeafA);
  var SddlA: string:= (if LeafA <> '' then Sddl('\\.\pipe\' + LeafA) else '');
  FRec.Add(ID_N2A, TS6.Count(SddlA, '\(A;') = 1, SddlA);
  FRec.Add(ID_N2B, SddlA.Contains(';;;' + FSid + ')'));
  FRec.Add(ID_N2C, (SddlA <> '') and not TS6.Has(SddlA, ';;;(WD|BU|AU|S-1-1-0|S-1-5-11|S-1-5-32-545)\)') and SddlA.StartsWith('D:'), SddlA);
  var Ctl: string:= EveryonePipeSddl;
  FRec.Add(ID_N2P, TS6.Has(Ctl, ';;;(WD|S-1-1-0)\)'), Ctl);
  FRec.Add(ID_T1, TcpListeners(A.Live.Pid) = 0);
  var Src: string:= TS6.Repo(UNIT_PAS);
  FRec.Add(ID_T2, Src <> '', UNIT_PAS);
  FRec.Add(ID_T3, (Src <> '') and not TS6.Has(Src, SOCK_RX));
  FRec.Add(ID_T3P, TS6.Has(Src + #10'  listen(S, 5);', SOCK_RX));
  FRec.Add(ID_T4, TS6.Has(Src, 'D:P\(A;;GA;;;'));
  FRec.Add(ID_T5, TS6.Has(Src, 'CreateNamedPipe\w*\(') and not TRegEx.IsMatch(Src, 'CreateNamedPipe\w*\([^;]*,\s*nil\s*\)', [roSingleLine]));
  var Gate: Integer:= TS6.Count(Src + TDLPaths.CliSource, 'ControlChannelEnabledFor');
  FRec.Add(ID_T6, Gate >= 3, 'sites=' + IntToStr(Gate));  // dl:ok magic-literal@e35d -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  // U: a stray message changes nothing
  var Ru: string:= (if LeafA <> '' then SendCtl(LeafA, 'reindex-everything-now', CTL_TIMEOUT_MS) else '');
  FRec.Add(ID_U1, Ru = 'unknown'#9 + IntToStr(A.Live.Pid), 'got [' + Ru + ']');
  FRec.Add(ID_U2, not A.Live.WaitExit(0));
  FRec.Add(ID_U3, Hover(A, 20));  // dl:ok magic-literal@f1bd -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  var Rs: string:= (if LeafA <> '' then SendCtl(LeafA, 'status', CTL_TIMEOUT_MS) else '');
  var F: TArray<string>:= Rs.Split([#9]);
  var HasDb: Boolean:= False;
  for var I: Integer:= 4 to High(F) do  // dl:ok magic-literal@ceac -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    if F[I] = C1 then
      HasDb:= True;
  FRec.Add(ID_U4, (Length(F) >= STATUS_FIELDS) and (F[0] = 'status') and (F[1] = IntToStr(A.Live.Pid)) and HasDb, 'got [' + Rs + ']');
end;

procedure TRun.Serve;
begin
  var C2: string:= Copy('c2.sqlite');
  FBsrv:= TEng.Create;
  Own(FBsrv);
  FBsrv.Live:= TS6Live.Create(TS2.Exe, ['serve', '--db', C2], FFx.Work);
  FC2:= C2;
  Sleep(GRACE_LOW_MS);
  FRec.Add(ID_G0, not FBsrv.Live.WaitExit(0), 'pid ' + IntToStr(FBsrv.Live.Pid));
  var LeafB: string:= Format('drag-lint-ctl-%s-s%s-p%d', [FSid, FSession, FBsrv.Live.Pid]);
  FRec.Add(ID_G1, not PipeExists(LeafB), LeafB);
end;

procedure TRun.DryRun;
begin
  var Pa: string:= IntToStr(FA.Live.Pid);
  var D: TS6Verb:= Verb(['shutdown', '--dry-run']);
  try
    FRec.Add(ID_D1, D.ExitCode = 0, 'exit ' + IntToStr(D.ExitCode) + ': ' + D.Err);
    FRec.Add(ID_D2, TS6.Has(D.Out, '(?m)^\s*pid\s+' + Pa + '\b'), D.Out);
    FRec.Add(ID_D2B, TS6.Has(D.Out, '(?m)^\s*pid\s+' + Pa + '\s+lsp\s'));
    FRec.Add(ID_D3, D.Out.Contains(FC1));
    FRec.Add(ID_D4, not TS6.Has(D.Out, '\b' + IntToStr(FBsrv.Live.Pid) + '\b'));
    FRec.Add(ID_D5, TS6.Has(D.Out, '(?i)dry run'));
  finally
    D.Free;
  end;
  FRec.Add(ID_D6, not FA.Live.WaitExit(0));
  FRec.Add(ID_D7, Md5(FC1) = FMd5C1);
  var O: TS6Verb:= Verb(['shutdown', '--dry-run', '--db', FC2]);
  try
    FRec.Add(ID_D8, (O.ExitCode = 0) and not TS6.Has(O.Out, '\b' + Pa + '\b'), O.Out);
  finally
    O.Free;
  end;
end;

procedure TRun.Killed;
begin
  var C3: string:= Copy('c3.sqlite');
  var K: TEng:= StartLsp(C3, []);
  FRec.Add(ID_K1, K.Init);
  K.Live.Kill;
  K.Live.WaitExit(EXIT_MS);
  FRec.Add(ID_K2, Sidecars(C3) <> '', 'sidecars=' + Sidecars(C3));
end;

procedure TRun.Stand;
begin
  var AuditFile: string:= TPath.Combine(GetEnvironmentVariable('LOCALAPPDATA'), 'drag-lint\control-channel-audit.log');
  var Before: Integer:= Length(AuditLines(AuditFile));
  var Pa: string:= IntToStr(FA.Live.Pid);
  var S: TS6Verb:= Verb(['shutdown', '--db', FC1, '--wait', '15']);
  try
    FRec.Add(ID_S1, S.ExitCode = 0, 'exit ' + IntToStr(S.ExitCode) + ': ' + S.Out + S.Err);
    FRec.Add(ID_S2, TS6.Has(S.Out, 'pid\s+' + Pa + '\b.*exiting') and S.Out.Contains('exited'), S.Out);
    var ExitedA: Boolean:= Exited(FA, EXIT_MS);
    FRec.Add(ID_S3, ExitedA);
    FRec.Add(ID_S4, ExitedA and (FA.Live.ExitCode = 0), 'code ' + IntToStr(FA.Live.ExitCode));
    FRec.Add(ID_S5, Sidecars(FC1) = '', 'sidecars=' + Sidecars(FC1));
    FRec.Add(ID_S6, Md5(FC1) = FMd5C1);
    var ErrA: string:= FA.Live.StdErr;
    FRec.Add(ID_S7, TS6.Has(ErrA, 'control channel:.*honoured.*asked by pid ' + IntToStr(S.Pid) + '\b'), ErrA);
    var After: TArray<string>:= AuditLines(AuditFile);
    var Tail: string:= '';
    for var I: Integer:= Max(0, High(After) - 2) to High(After) do
      Tail:= Tail + After[I] + ' / ';
    FRec.Add(ID_S8, (Length(After) > Before) and TS6.Has(Tail, '\b' + Pa + '\b'), Tail);
  finally
    S.Free;
  end;
  FRec.Add(ID_S9, not PipeExists(FLeafA));
  FRec.Add(ID_S10, not FBsrv.Live.WaitExit(0));
end;

procedure TRun.Busy;
begin
  var C4: string:= Copy('c4.sqlite');
  FC4:= C4;
  var Md4: string:= Md5(C4);
  FBz:= StartLsp(C4, []);
  FRec.Add(ID_B0, FBz.Init);
  var LeafBz: string:= Leaf(FBz, 5000);  // dl:ok large-magic-number@c2fa, magic-literal@c2fa -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  OpenBig(FBz);
  var T0: UInt64:= GetTickCount64;
  var Rb: string:= (if LeafBz <> '' then SendCtl(LeafBz, 'shutdown'#9'1', CTL_TIMEOUT_MS) else '');
  FRec.Add(ID_B1, Rb = 'busy'#9 + IntToStr(FBz.Live.Pid) + #9'textDocument/didOpen', 'got [' + Rb + '] after ' + IntToStr(GetTickCount64 - T0) + ' ms');
  FRec.Add(ID_B2, not FBz.Live.WaitExit(0));
  FRec.Add(ID_B3, WaitUntil(function: Boolean
    begin
      FBz.Live.Pump(40);  // dl:ok large-magic-number@2354, magic-literal@2354 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      Result:= FBz.Live.PubCount(FBigUri) > 0;
    end, PUB_MS div WAIT_SCALE));
  FRec.Add(ID_B4, Md5(C4) = Md4);
  FRec.Add(ID_B5, ErrHas(FBz, 'control channel:.*REFUSED.*textDocument/didOpen', 5000));  // dl:ok large-magic-number@7b0b -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check
end;

procedure TRun.Force;
begin
  FRec.Add(ID_F10, Hover(FBz, 30));  // dl:ok magic-literal@b420 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  // barrier (not a runner check): the control listener of the engine that just refused answers a status again before the verb asks
  WaitUntil(function: Boolean
    begin
      FBz.Live.Pump(VERB_SLICE_MS);
      Result:= SendCtl(FBz.Leaf, 'status', CTL_TIMEOUT_MS).StartsWith('status');
    end, EXIT_MS);
  var F1: TS6Verb:= Verb(['shutdown', '--db', FC4, '--wait', '60', '--force']);
  try
    FRec.Add(ID_F11, F1.ExitCode = 0, F1.Out + F1.Err);
    FRec.Add(ID_F12, not F1.Out.Contains('ESCALAT'), F1.Out);
  finally
    F1.Free;
  end;
  FRec.Add(ID_F13, Exited(FBz, EXIT_MS) and (FBz.Live.ExitCode = 0));
  FRec.Add(ID_F14, Sidecars(FC4) = '', 'sidecars=' + Sidecars(FC4));
  var C5: string:= Copy('c5.sqlite');
  var Fz: TEng:= StartLsp(C5, []);
  FRec.Add(ID_F20, Fz.Init);
  Leaf(Fz, 5000);  // dl:ok large-magic-number@a6a9, magic-literal@a6a9 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  OpenBig(Fz);
  { One second each: --wait 0 is the default of five, and after two of those a fast PC is no longer busy (about 8 s). }
  var A: TS6Verb:= Verb(['shutdown', '--db', C5, '--wait', '1']);
  try
    FRec.Add(ID_F21, (A.ExitCode = 1) and A.Out.Contains('BUSY'), 'exit ' + IntToStr(A.ExitCode) + ': ' + A.Out);
  finally
    A.Free;
  end;
  FRec.Add(ID_F22, not Fz.Live.WaitExit(0));
  var B: TS6Verb:= Verb(['shutdown', '--db', C5, '--wait', '1', '--force']);
  try
    FRec.Add(ID_F23, B.Out.Contains('ESCALAT'), B.Out);
    FRec.Add(ID_F25, B.Out.Contains('BUSY') and (B.Out.IndexOf('BUSY') < B.Out.IndexOf('ESCALAT')));
  finally
    B.Free;
  end;
  FRec.Add(ID_F24, Exited(Fz, EXIT_MS));
end;

procedure TRun.Hang;
begin
  // H: read cancelled, stores never close -> busy after the grace
  var C6: string:= Copy('c6.sqlite');
  var Hz: TEng:= StartLsp(C6, ['DRAGLINT_TEST_HANG_STORE_CLOSE_MS', '9000', 'DRAGLINT_TEST_STORE_CLOSE_GRACE_MS', '1500']);
  FRec.Add(ID_H0, Hz.Init);
  var LeafH: string:= Leaf(Hz, 5000);  // dl:ok large-magic-number@6ab3, magic-literal@6ab3 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  Served(Hz);
  Hover(Hz, 41);  // dl:ok large-magic-number@9dad, magic-literal@9dad -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  var T0: UInt64:= GetTickCount64;
  var Rh: string:= (if LeafH <> '' then SendCtl(LeafH, 'shutdown'#9'5000', CTL_TIMEOUT_MS) else '');
  var HangMs: Int64:= Int64(GetTickCount64 - T0);
  FRec.Add(ID_H1, Rh = 'busy'#9 + IntToStr(Hz.Live.Pid) + #9'stand-down started but not finished', 'got [' + Rh + '] after ' + IntToStr(HangMs) + ' ms');
  FRec.Add(ID_H2, (HangMs >= GRACE_LOW_MS) and (HangMs < HANG_HIGH_MS), IntToStr(HangMs) + ' ms');
  FRec.Add(ID_H3, ErrHas(Hz, AUDIT_RX, 5000));  // dl:ok large-magic-number@cf24, magic-literal@cf24 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  FRec.Add(ID_H4, Exited(Hz, 30000));  // dl:ok large-magic-number@81da, magic-literal@81da -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  // H-S: after a store-close BUSY reply the engine exits promptly and the grace is named in ms
  var C8: string:= Copy('c8.sqlite');
  var Hs: TEng:= StartLsp(C8, ['DRAGLINT_TEST_HANG_STORE_CLOSE_MS', '3000', 'DRAGLINT_TEST_STORE_CLOSE_GRACE_MS', '500']);
  FRec.Add(ID_HS0, Hs.Init);
  var LeafS: string:= Leaf(Hs, 5000);  // dl:ok large-magic-number@56e3, magic-literal@56e3 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  Served(Hs);
  Hover(Hs, 42);  // dl:ok large-magic-number@033a, magic-literal@033a -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  T0:= GetTickCount64;
  var Rs: string:= (if LeafS <> '' then SendCtl(LeafS, 'shutdown'#9'5000', CTL_TIMEOUT_MS) else '');
  FRec.Add(ID_HS1, TS6.Has(Rs, '^busy\t') and Rs.Contains('not finished'), 'got [' + Rs + ']');
  var HsExited: Boolean:= Exited(Hs, 30000);  // dl:ok large-magic-number@8694, magic-literal@8694 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  var HsMs: Int64:= Int64(GetTickCount64 - T0);
  FRec.Add(ID_HS2, HsExited and (HsMs < HS_PROMPT_MS), IntToStr(HsMs) + ' ms');
  FRec.Add(ID_HS3, ErrHas(Hs, 'not closed its stores after 500 ms', 5000));  // dl:ok large-magic-number@2e3a, duplicate-code@2e3a -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: parallel per-case sessions transcribed from the runner; sharing the block would hide which case a check belongs to
  // H-P: positive control: hang shorter than the grace -> exiting
  var C7: string:= Copy('c7.sqlite');
  var Hp: TEng:= StartLsp(C7, ['DRAGLINT_TEST_HANG_STORE_CLOSE_MS', '1000', 'DRAGLINT_TEST_STORE_CLOSE_GRACE_MS', '6000']);
  FRec.Add(ID_HP0, Hp.Init);
  var LeafP: string:= Leaf(Hp, 5000);  // dl:ok large-magic-number@c579, magic-literal@c579 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  Served(Hp);
  Hover(Hp, 43);  // dl:ok large-magic-number@ebb4, magic-literal@ebb4 -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  T0:= GetTickCount64;
  var Rp: string:= (if LeafP <> '' then SendCtl(LeafP, 'shutdown'#9'5000', CTL_TIMEOUT_MS) else '');
  var HpMs: Int64:= Int64(GetTickCount64 - T0);
  FRec.Add(ID_HP1, TS6.Has(Rp, '^exiting\t' + IntToStr(Hp.Live.Pid) + '\b'), 'got [' + Rp + '] after ' + IntToStr(HpMs) + ' ms');
  FRec.Add(ID_HP2, HpMs >= HP_MIN_MS, IntToStr(HpMs) + ' ms');
  var HpExited: Boolean:= Exited(Hp, EXIT_MS);
  FRec.Add(ID_HP3, HpExited and (Hp.Live.ExitCode = 0));
  FRec.Add(ID_HP4, HpExited and not TS6.Has(Hp.Live.StdErr, AUDIT_RX));
end;

constructor TRun.Create(pRec: TC4Rec);
begin
  inherited Create;
  FRec:= pRec;
  FFx:= TC4Fx.Create('t4fs6cc');
end;

destructor TRun.Destroy;
begin
  for var E: TEng in FEngs do
    E.Free;
  FFx.Free;
  inherited Destroy;
end;

procedure TRun.Go;
begin
  Header;
  Pipes;
  Serve;
  DryRun;
  Killed;
  Stand;
  Busy;
  Force;
  Hang;
  TS6Wide.Run(FRec, FFx.Work, FPristine);
end;

procedure TDLT4fs6ControlChannelGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Run: TRun:= TRun.Create(FRec);
  try
    Run.Go;
  finally
    Run.Free;
  end;
end;

procedure TDLT4fs6ControlChannelGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs6ControlChannelGuardTest.T1ControlChannelGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function AllIds: TArray<string>;
begin
  Result:= [ID_V1, ID_V2, ID_L1, ID_L2, ID_L3, ID_N1, ID_N2A, ID_N2B, ID_N2C, ID_N2P, ID_T1, ID_T2, ID_T3, ID_T3P, ID_T4, ID_T5,
    ID_T6, ID_U1, ID_U2, ID_U3, ID_U4, ID_G0, ID_G1, ID_D1, ID_D2, ID_D2B, ID_D3, ID_D4, ID_D5, ID_D6, ID_D7, ID_D8, ID_K1, ID_K2, ID_S1, ID_S2, ID_S3, ID_S4, ID_S5,
    ID_S6, ID_S7, ID_S8, ID_S9, ID_S10, ID_B0, ID_B1, ID_B2, ID_B3, ID_B4, ID_B5, ID_F10, ID_F11, ID_F12, ID_F13, ID_F14, ID_F20, ID_F21, ID_F22, ID_F23, ID_F24,
    ID_F25, ID_H0, ID_H1, ID_H2, ID_H3, ID_H4, ID_HS0, ID_HS1, ID_HS2, ID_HS3, ID_HP0, ID_HP1, ID_HP2, ID_HP3, ID_HP4];
  Result:= Result + TS6Wide.Ids;
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1ControlChannelGuardCheck', AllIds);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs6ControlChannelGuardTest);

end.
