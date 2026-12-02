program TeardownHost;

{ v1.62 SHUTDOWN-AV host: does to TeardownProbe.bpl what bds.exe does to the
  drag-lint plugin at exit -- LoadPackage, UnloadPackage -- and then lets the
  probe's still-running worker wake up. Built WITH the rtl runtime package so
  ThreadProc runs from rtl370.bpl exactly as in the IDE.

  v1.63 SHUT2: the first parameter picks the scenario (passed to the probe in
  DL_TEARDOWN_PROBE_MODE):
    thread   (default) the probe's worker outlives its join and wakes after the unload;
    queue    (H2) the probe queues a closure on the main thread; after the unload
             the host pumps CheckSynchronize, as the IDE's message loop does;
    replace  (H3) thread, and between load and unload the host tries to overwrite
             the loaded BPL in place, then renames it and puts another file at its
             path -- the case "BPL replaced on disk while loaded".

  Output (stdout), one line each:
    LOADED / UNLOADED / AV at <module>+<offset> reading <address> / SURVIVED
    OVERWRITE REFUSED=Y|N, RENAMED=Y|N, REPLACED=Y|N (replace only)
    PROBE MODULE STILL MAPPED=Y|N
  Exit 0 = survived, 3 = access violation, 2 = setup failure. }

{$APPTYPE CONSOLE}

uses
    Winapi.Windows
  , System.SysUtils
  , System.Classes
  ;

const
  GATE_ENV  = 'DL_TEARDOWN_PROBE_GATE';
  MODE_ENV  = 'DL_TEARDOWN_PROBE_MODE';
  MODE_QUEUE   = 'queue';
  MODE_REPLACE = 'replace';
  OLD_SUFFIX   = '.old';
  PUMP_ROUNDS  = 10;
  PUMP_SLEEP_MS = 20;
  PROBE_BPL = 'TeardownProbe.bpl';
  EXIT_AV   = 3;
  EXIT_SETUP = 2;
  WAKE_SETTLE_MS = 1500;
  STATUS_AV = $C0000005;
  FLAG_UNCHANGED_REFCOUNT = 2;
  FLAG_FROM_ADDRESS = 4;

function GetModuleHandleExW(AFlags: DWORD; AName: PWideChar; var AModule: HMODULE): BOOL; stdcall;
  external kernel32 name 'GetModuleHandleExW';
function AddVectoredExceptionHandler(AFirst: ULONG; AHandler: Pointer): Pointer; stdcall;
  external kernel32 name 'AddVectoredExceptionHandler';

procedure Say(const S: string);
var
  A: AnsiString;
  N: DWORD;
begin
  A:= AnsiString(S + #13#10);
  WriteFile(GetStdHandle(STD_OUTPUT_HANDLE), PAnsiChar(A)^, Length(A), N, nil); // dl:ok ignored-must-use-result@251e -- test harness: a failed console write / close at exit changes no assertion
end;

function ModuleAt(AAddr: Pointer): string;
var
  H  : HMODULE;
  Buf: array[0..MAX_PATH] of Char;
begin
  Result:= '?';
  if GetModuleHandleExW(FLAG_FROM_ADDRESS or FLAG_UNCHANGED_REFCOUNT, PWideChar(AAddr), H) then
  begin
    GetModuleFileName(H, Buf, MAX_PATH);
    Result:= Format('%s+%x', [ExtractFileName(Buf), NativeUInt(AAddr) - NativeUInt(H)]);
  end;
end;

function YN(AOk: Boolean): string;
begin
  Result:= if AOk then 'Y' else 'N';
end;

{ H3: a loaded image cannot be overwritten in place; a rename + new file leaves
  the mapping untouched (the loader keeps the original section). }
procedure ReplaceOnDisk(const ABpl: string);
begin
  Say('OVERWRITE REFUSED=' + YN(not CopyFile(PChar(ParamStr(0)), PChar(ABpl), False)));
  Say('RENAMED=' + YN(MoveFile(PChar(ABpl), PChar(ABpl + OLD_SUFFIX))));
  Say('REPLACED=' + YN(CopyFile(PChar(ParamStr(0)), PChar(ABpl), False)));
end;

function OnException(P: PExceptionPointers): Integer; stdcall;
var
  Rec: PExceptionRecord;
begin
  Rec:= P^.ExceptionRecord;
  if Rec^.ExceptionCode = STATUS_AV then
  begin
    Say(Format('AV at %s reading %p', [ModuleAt(Rec^.ExceptionAddress),
      Pointer(Rec^.ExceptionInformation[1])]));
    ExitProcess(EXIT_AV);
  end;
  Result:= 0; { EXCEPTION_CONTINUE_SEARCH }
end;

var
  Gate   : THandle;
  GateName: string;
  Pkg    : HMODULE;
  Mode   : string;
  Bpl    : string;
  I      : Integer;
begin
  SetErrorMode(SEM_FAILCRITICALERRORS or SEM_NOGPFAULTERRORBOX);
  AddVectoredExceptionHandler(1, @OnException);
  GateName:= Format('DLTeardownProbeGate_%d', [GetCurrentProcessId]);
  Gate:= CreateEvent(nil, True, False, PChar(GateName));
  SetEnvironmentVariable(GATE_ENV, PChar(GateName));
  Mode:= LowerCase(ParamStr(1));
  SetEnvironmentVariable(MODE_ENV, PChar(Mode));
  Bpl:= ExtractFilePath(ParamStr(0)) + PROBE_BPL;
  try
    Pkg:= LoadPackage(Bpl);
  except
    on E: Exception do
    begin
      Say('SETUP FAILED: ' + E.Message);
      ExitProcess(EXIT_SETUP);
    end;
  end;
  Say('LOADED');
  if Mode = MODE_REPLACE then ReplaceOnDisk(Bpl);
  UnloadPackage(Pkg);
  Say('UNLOADED');
  SetEvent(Gate); // dl:ok ignored-must-use-result@ef53 -- test harness: a failed console write / close at exit changes no assertion
  { what the IDE's message loop does after the unload: run whatever is queued }
  for I:= 1 to PUMP_ROUNDS do
  begin
    CheckSynchronize(0);
    Sleep(PUMP_SLEEP_MS);
  end;
  Sleep(WAKE_SETTLE_MS);
  Say('PROBE MODULE STILL MAPPED=' + (if GetModuleHandle(PROBE_BPL) <> 0 then 'Y' else 'N'));
  Say('SURVIVED');
  CloseHandle(Gate);
end.
