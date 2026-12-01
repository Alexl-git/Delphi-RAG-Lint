program TeardownHost;

{ v1.62 SHUTDOWN-AV host: does to TeardownProbe.bpl what bds.exe does to the
  drag-lint plugin at exit -- LoadPackage, UnloadPackage -- and then lets the
  probe's still-running worker wake up. Built WITH the rtl runtime package so
  ThreadProc runs from rtl370.bpl exactly as in the IDE.

  Output (stdout), one line each:
    LOADED / UNLOADED / AV at <module>+<offset> reading <address> / SURVIVED
    PROBE MODULE STILL MAPPED=Y|N
  Exit 0 = survived, 3 = access violation, 2 = setup failure. }

{$APPTYPE CONSOLE}

uses
    Winapi.Windows
  , System.SysUtils
  ;

const
  GATE_ENV  = 'DL_TEARDOWN_PROBE_GATE';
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
begin
  SetErrorMode(SEM_FAILCRITICALERRORS or SEM_NOGPFAULTERRORBOX);
  AddVectoredExceptionHandler(1, @OnException);
  GateName:= Format('DLTeardownProbeGate_%d', [GetCurrentProcessId]);
  Gate:= CreateEvent(nil, True, False, PChar(GateName));
  SetEnvironmentVariable(GATE_ENV, PChar(GateName));
  try
    Pkg:= LoadPackage(ExtractFilePath(ParamStr(0)) + PROBE_BPL);
  except
    on E: Exception do
    begin
      Say('SETUP FAILED: ' + E.Message);
      ExitProcess(EXIT_SETUP);
    end;
  end;
  Say('LOADED');
  UnloadPackage(Pkg);
  Say('UNLOADED');
  SetEvent(Gate); // dl:ok ignored-must-use-result@ef53 -- test harness: a failed console write / close at exit changes no assertion
  Sleep(WAKE_SETTLE_MS);
  Say('PROBE MODULE STILL MAPPED=' + (if GetModuleHandle(PROBE_BPL) <> 0 then 'Y' else 'N'));
  Say('SURVIVED');
  CloseHandle(Gate);
end.
