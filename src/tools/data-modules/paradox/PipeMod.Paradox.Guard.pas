unit PipeMod.Paradox.Guard;

{ Keeps dl-data-paradox.exe away from other BDE programs while it reads.

  All BDE programs of one Windows session share one buffer memory. When one of them writes a BLOB of several megabytes,
  another one that reads at that moment can get blocks of the BLOB as rows of its own table, or an early end of the
  table, mostly without an error (measured 2026-12-28 with two ordinary BDE programs, none of this module). The fault is
  in the BDE and cannot be repaired here, so the module refuses to read beside another BDE program.

  The buffer memory is the named file mapping BMMEMNAME. Each BDE program holds exactly one handle to it, so its handle
  count is the number of BDE programs of this Windows session. }

interface

uses
  Winapi.Windows,
  System.Classes,
  System.SyncObjs,
  DRagLint.PipeMod.Driver;

const
  /// <summary>Error code: another BDE program runs, or started during the read; the rows cannot be trusted.</summary>
  PDX_E_OTHER_BDE = 'E_OTHER_BDE';
  /// <summary>Warning code: the caller allowed other BDE programs; the rows may be wrong.</summary>
  PDX_W_OTHER_BDE = 'W_OTHER_BDE';

type
  /// <summary>What to do about other BDE programs.</summary>
  TPdxOtherBde = (obRefuse, obAllow);

  /// <summary>Looks for other BDE programs all the time and remembers the first sighting.</summary>
  TPdxBdeWatch = class(TThread)
  private
    FSeen: Integer;
    FText: string;
    FNamed: TEvent;
    procedure Name(const pText: string);
  protected
    procedure Execute; override;
  public
    /// <summary>Creates the watch, suspended.</summary>
    constructor Create;
    /// <summary>Ends the watch.</summary>
    destructor Destroy; override;
    /// <summary>Looks once, now; called by Execute and by the reading thread.</summary>
    /// <returns>True when another BDE program was seen now or earlier.</returns>
    function Look: Boolean;
    /// <summary>True when another BDE program was seen; does not look.</summary>
    /// <returns>The flag.</returns>
    function Seen: Boolean;
    /// <summary>What was seen first; waits until its name is known. Valid once Look or Seen returned True.</summary>
    /// <returns>The clause for the message.</returns>
    function Text: string;
  end;

  /// <summary>The guard of one connection: Enter before the BDE session opens, Watch after it opened, Check while reading;
  /// free it after the BDE session is closed.</summary>
  /// <remarks>Runs of this module wait for each other through a mutex of the Windows session; the mutex belongs to the
  /// thread that called Enter, so Enter and Free must run on the same thread. BDE programs of other Windows sessions are
  /// not looked for.</remarks>
  TPdxBdeGuard = class
  private
    FContext: IPipeModContext;
    FMode: TPdxOtherBde;
    FMutex: THandle;
    FOwned: Boolean;
    FWatch: TPdxBdeWatch;
    procedure WaitForOwnRuns(pWaitMs: Cardinal);
  public
    /// <summary>Creates the guard; nothing is looked at yet.</summary>
    /// <param name="pContext">Receives the log lines and warnings.</param>
    /// <param name="pMode">Refuse or allow other BDE programs.</param>
    constructor Create(const pContext: IPipeModContext; pMode: TPdxOtherBde);
    /// <summary>Stops the watch and lets the next run of this module go on.</summary>
    destructor Destroy; override;
    /// <summary>Waits for other runs of this module, then refuses when another BDE program runs.</summary>
    /// <param name="pWaitMs">Longest wait for the other runs.</param>
    /// <exception cref="EPipeModError">E_OTHER_BDE; E_CANCELLED when the host cancels the wait.</exception>
    procedure Enter(pWaitMs: Cardinal);
    /// <summary>Starts to watch; the BDE session of this process must be open.</summary>
    /// <exception cref="EPipeModError">E_OTHER_BDE.</exception>
    procedure Watch;
    /// <summary>Refuses when another BDE program was seen since Watch.</summary>
    /// <param name="pTable">Table that is read, for the error.</param>
    /// <param name="pRow">Row (0-based, -1 = none), for the error.</param>
    /// <param name="pLookNow">True looks once more now; False uses what the watch has seen.</param>
    /// <exception cref="EPipeModError">E_OTHER_BDE.</exception>
    procedure Check(const pTable: string; pRow: Int64; pLookNow: Boolean);
  end;

/// <summary>Counts the BDE programs of this Windows session, this process included.</summary>
/// <returns>The number, 0 = none, -1 = Windows did not tell.</returns>
function PdxBdeUsers: Integer;

/// <summary>Names the other BDE programs of this Windows session.</summary>
/// <returns>'NAME.EXE (process 123)', comma separated; '' when none could be read, which does not mean that none runs.</returns>
function PdxBdePrograms: string;

implementation

uses
  Winapi.TlHelp32,
  Winapi.MMSystem,
  System.SysUtils,
  DRagLint.PipeMod.Protocol;

const
  BUFFER_MAPPING = 'BMMEMNAME';
  BDE_DLL = 'idapi32.dll';
  OWN_RUNS_MUTEX = 'drag-lint-dl-data-paradox';
  LOOK_EVERY_MS = 1; // a visit shorter than about 2 ms can stay unseen; to write a large BLOB takes far longer
  WAIT_SLICE_MS = 200;
  NAME_MS = 10_000;
  LEAVE_MS = 3000; // a BDE program that is just ending gets this long
  OBJECT_BASIC_INFORMATION = 0;
  REASON = 'the BDE shares its memory between all programs, and rows can be wrong or missing while another one writes';
  ADVICE = 'close it and run again, or pass "other-bde":"allow" in the connection (--other-bde allow) at your own risk';

type
  TObjectBasicInformation = record
    Attributes: Cardinal;
    GrantedAccess: Cardinal;
    HandleCount: Cardinal;
    PointerCount: Cardinal;
    Rest: array[0..9] of Cardinal;
  end;

var
  GLook: TCriticalSection; // the handle of a look would be counted by a second look at the same time

function NtQueryObject(pHandle: THandle; pClass: Cardinal; pInfo: Pointer; pSize: Cardinal; pReturned: PCardinal): Integer;
  stdcall; external 'ntdll.dll';

function PdxBdeUsers: Integer;
var
  VMapping: THandle;
  VInfo: TObjectBasicInformation;
begin
  GLook.Enter;
  try
    VMapping := OpenFileMapping(FILE_MAP_READ, False, BUFFER_MAPPING);
    if VMapping = 0 then
      Exit(if GetLastError = ERROR_FILE_NOT_FOUND then 0 else -1);
    try
      VInfo := Default(TObjectBasicInformation);
      if NtQueryObject(VMapping, OBJECT_BASIC_INFORMATION, @VInfo, SizeOf(VInfo), nil) <> 0 then
        Exit(-1);
      Result := Integer(VInfo.HandleCount) - 1;
    finally
      CloseHandle(VMapping);
    end;
  finally
    GLook.Leave;
  end;
end;

function LoadsBde(pProcess: Cardinal): Boolean;
var
  VSnapshot: THandle;
  VModule: TModuleEntry32;
begin
  Result := False;
  VSnapshot := CreateToolhelp32Snapshot(TH32CS_SNAPMODULE, pProcess);
  if VSnapshot = INVALID_HANDLE_VALUE then
    Exit; // a 64-bit program (cannot load the BDE) or one this user may not read
  try
    VModule.dwSize := SizeOf(VModule);
    var VMore := Module32First(VSnapshot, VModule);
    while VMore do
    begin
      if SameText(VModule.szModule, BDE_DLL) then
        Exit(True);
      VMore := Module32Next(VSnapshot, VModule);
    end;
  finally
    CloseHandle(VSnapshot);
  end;
end;

function PdxBdePrograms: string;
var
  VSnapshot: THandle;
  VProcess: TProcessEntry32;
  VNames: TArray<string>;
begin
  Result := '';
  VSnapshot := CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if VSnapshot = INVALID_HANDLE_VALUE then
    Exit;
  try
    VProcess.dwSize := SizeOf(VProcess);
    var VMore := Process32First(VSnapshot, VProcess);
    while VMore do
    begin
      if (VProcess.th32ProcessID <> 0) and (VProcess.th32ProcessID <> GetCurrentProcessId) and
        LoadsBde(VProcess.th32ProcessID) then
        VNames := VNames + [Format('%s (process %d)', [PmAscii(VProcess.szExeFile), VProcess.th32ProcessID])];
      VMore := Process32Next(VSnapshot, VProcess);
    end;
    Result := string.Join(', ', VNames);
  finally
    CloseHandle(VSnapshot);
  end;
end;

{ Who else uses the BDE, as a clause; pUsers is what PdxBdeUsers said. }
function Others(pUsers: Integer): string;
begin
  Result := PdxBdePrograms;
  if Result <> '' then
    Exit('another BDE program runs: ' + Result);
  Result := if pUsers > 0 then
    'another BDE program runs; its name could not be read (it may have ended, or run as another user or as administrator)'
  else
    'Windows did not tell whether another BDE program runs';
end;

function Refusal(const pWhat: string): EPipeModError;
begin
  Result := EPipeModError.CreateCode(PDX_E_OTHER_BDE, Format('paradox: %s; %s; %s', [pWhat, REASON, ADVICE]));
end;

{ TPdxBdeWatch }

constructor TPdxBdeWatch.Create;
begin
  inherited Create(True);
  FNamed := TEvent.Create(nil, True, False, '');
end;

destructor TPdxBdeWatch.Destroy;
begin
  inherited; // the thread has ended after this
  FNamed.Free;
end;

procedure TPdxBdeWatch.Name(const pText: string);
begin
  FText := pText;
  FNamed.SetEvent;
end;

function TPdxBdeWatch.Seen: Boolean;
begin
  Result := TInterlocked.CompareExchange(FSeen, 0, 0) <> 0;
end;

function TPdxBdeWatch.Look: Boolean;
var
  VUsers: Integer;
begin
  if Seen then
    Exit(True);
  VUsers := PdxBdeUsers;
  if VUsers = 1 then // this process alone
    Exit(False);
  // the flag first: to find the name takes about 100 ms, and the other program can be gone by then
  if TInterlocked.Exchange(FSeen, 1) = 0 then
    Name(Others(VUsers));
  Result := True;
end;

function TPdxBdeWatch.Text: string;
begin
  Result := if FNamed.WaitFor(NAME_MS) = wrSignaled then FText else 'another BDE program runs';
end;

procedure TPdxBdeWatch.Execute;
begin
  timeBeginPeriod(LOOK_EVERY_MS); // else a Sleep of 1 ms takes about 15
  try
    try
      while not Terminated and not Look do
        Sleep(LOOK_EVERY_MS);
    finally
      timeEndPeriod(LOOK_EVERY_MS);
    end;
  except
    on E: Exception do
    begin
      // a watch that no longer looks must not read as "nobody there"
      TInterlocked.Exchange(FSeen, 1);
      Name('the watch for other BDE programs stopped: ' + PmAscii(E.Message));
    end;
  end;
end;

{ TPdxBdeGuard }

constructor TPdxBdeGuard.Create(const pContext: IPipeModContext; pMode: TPdxOtherBde);
begin
  inherited Create;
  FContext := pContext;
  FMode := pMode;
end;

destructor TPdxBdeGuard.Destroy;
begin
  FWatch.Free; // terminates and waits
  if FOwned then
    ReleaseMutex(FMutex);
  if FMutex <> 0 then
    CloseHandle(FMutex);
  inherited;
end;

procedure TPdxBdeGuard.WaitForOwnRuns(pWaitMs: Cardinal);
var
  VStart: UInt64;
  VTold: Boolean;
begin
  FMutex := CreateMutex(nil, False, OWN_RUNS_MUTEX);
  if FMutex = 0 then
    raise Refusal('cannot tell whether another run of this module is active: ' + PmAscii(SysErrorMessage(GetLastError)));
  VStart := GetTickCount64;
  VTold := False;
  repeat
    // an abandoned mutex (a killed run) is ours as well
    FOwned := WaitForSingleObject(FMutex, WAIT_SLICE_MS) in [WAIT_OBJECT_0, WAIT_ABANDONED];
    if FOwned then
      Exit;
    if not VTold then
      FContext.Log('paradox: waiting for another run of this module to end');
    VTold := True;
    if FContext.Cancelled then
      raise EPipeModError.CreateCode(E_CANCELLED, 'paradox: cancelled while waiting for another run of this module');
  until GetTickCount64 - VStart >= pWaitMs;
  raise Refusal(Format('another run of this module is still active after %d s', [pWaitMs div MSecsPerSec]));
end;

procedure TPdxBdeGuard.Enter(pWaitMs: Cardinal);
var
  VStart: UInt64;
  VUsers: Integer;
begin
  if FMode = obAllow then
  begin
    var VNow: string := PdxBdePrograms;
    FContext.Warning(PDX_W_OTHER_BDE, 'paradox: other BDE programs are allowed: rows can be wrong while another program ' +
      'writes large BLOBs, and only the number of rows is checked' +
      (if VNow = '' then '' else '; running now: ' + VNow), '', '');
    Exit;
  end;
  WaitForOwnRuns(pWaitMs);
  if GetModuleHandle(BDE_DLL) <> 0 then
    Exit; // this process may be a user of the BDE already: Watch counts exactly
  VStart := GetTickCount64;
  repeat
    VUsers := PdxBdeUsers;
    if VUsers = 0 then
      Exit;
    Sleep(LOOK_EVERY_MS);
  until GetTickCount64 - VStart >= LEAVE_MS;
  raise Refusal(Others(VUsers));
end;

procedure TPdxBdeGuard.Watch;
begin
  if FMode = obAllow then
    Exit;
  FWatch := TPdxBdeWatch.Create;
  Check('', -1, True);
  FWatch.Priority := tpTimeCritical; // it sleeps nearly always, and must not miss a short visit on a busy machine
  FWatch.Start;
end;

procedure TPdxBdeGuard.Check(const pTable: string; pRow: Int64; pLookNow: Boolean);
begin
  if FWatch = nil then
    Exit;
  if (if pLookNow then FWatch.Look else FWatch.Seen) then
    raise Refusal(FWatch.Text).At(pTable, '', -1, pRow);
end;

initialization
  GLook := TCriticalSection.Create;

finalization
  GLook.Free;

end.
