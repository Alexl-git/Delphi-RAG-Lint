unit DLT.BdeGate;

/// <summary>One BDE test at a time, and none beside a foreign program that uses the BDE.</summary>
/// <remarks>The Borland Database Engine shares one state between all its processes on a machine. PS26-02B (2026-12-24): several test processes at once beside a running application left every new BDE process hanging at start. So a twin that starts a BDE process (PdxTests.exe, dl-data-paradox.exe) enters this gate first, and does not run while any other process has idapi32.dll loaded: a test must not disturb a program of the machine's user. A data load (a program named Loader*) closes the gate as soon as it runs, before it has loaded the BDE. Any other program that loads the BDE after the gate was entered is not seen.</remarks>

interface

type
  /// <summary>The held gate; releasing the last reference opens it.</summary>
  IBdeGate = interface  // dl:ok speculative-generality@2699 -- REVIEWED 2026-12-24 SELFLZ26: the interface releases the gate by reference count when the test ends
    ['{5B0B6C0E-7C1D-4C55-9B0D-3B7E0C2F9A41}']
  end;

  /// <summary>Entry to the gate.</summary>
  TDLBdeGate = class
  public
    const
      /// <summary>Programs whose name starts with this load data through the BDE.</summary>
      LOAD_PROGRAM = 'Loader';
    /// <summary>Waits for the other BDE tests of this machine (30 minutes at most), then looks for foreign BDE users. A running data load is refused at once.</summary>
    /// <param name="pWhy">Receives why the gate stayed closed, starting with SKIP.</param>
    /// <param name="pLoad">Start of the program names that are a data load.</param>
    /// <returns>The gate, or nil: then no BDE process may be started. Release it on the thread that entered.</returns>
    /// <exception cref="EOSError">The machine-wide mutex could not be created.</exception>
    class function Enter(out pWhy: string; const pLoad: string = LOAD_PROGRAM): IBdeGate;
    /// <summary>The processes that have a 32-bit module loaded.</summary>
    /// <param name="pModule">Module file name; case is ignored.</param>
    /// <returns>"name pid n" for each. A process this user may not read is not listed.</returns>
    class function UsersOf(const pModule: string): TArray<string>;
    /// <summary>The processes whose program name starts with a text.</summary>
    /// <param name="pStart">Start of the name; case is ignored.</param>
    /// <returns>"name pid n" for each.</returns>
    class function Running(const pStart: string): TArray<string>;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Winapi.Windows,
  Winapi.PsAPI,
  Winapi.TlHelp32;

const
  GATE_NAME = 'Global\dltester-bde';
  GATE_WAIT_MS = 1_800_000;
  BDE_DLL = 'idapi32.dll';
  MODULES_32BIT = 1;  { LIST_MODULES_32BIT }
  MAX_MODULES = 1024;

function EnumProcessModulesEx(pProcess: THandle; pModules: PHMODULE; pSize: DWORD; out pNeeded: DWORD; pFilter: DWORD): BOOL; stdcall;
  external 'psapi.dll';

type
  /// <summary>Owns the mutex.</summary>
  TBdeGate = class(TInterfacedObject, IBdeGate)
  strict private
    FMutex: THandle;
  public
    /// <summary>Takes over a mutex this thread owns.</summary>
    constructor Create(pMutex: THandle);
    /// <summary>Releases and closes it.</summary>
    destructor Destroy; override;
  end;

constructor TBdeGate.Create(pMutex: THandle);
begin
  inherited Create;
  FMutex:= pMutex;
end;

destructor TBdeGate.Destroy;
begin
  ReleaseMutex(FMutex);  // dl:ok ignored-must-use-result@5da2 -- REVIEWED 2026-12-24 PS26-02B: a destructor must not raise; it fails only on a thread that does not own the mutex (see Enter)
  CloseHandle(FMutex);
  inherited;
end;

/// <summary>True when a process has the 32-bit module loaded.</summary>
function Uses32(pPid: DWORD; const pModule: string): Boolean;
begin
  Result:= False;
  var Proc: THandle:= OpenProcess(PROCESS_QUERY_INFORMATION or PROCESS_VM_READ, False, pPid);
  if Proc = 0 then
    Exit;
  try
    var Mods: array[0..MAX_MODULES - 1] of HMODULE;
    var Needed: DWORD;
    if not EnumProcessModulesEx(Proc, @Mods[0], SizeOf(Mods), Needed, MODULES_32BIT) then
      Exit;
    var Found: Integer:= Min(Integer(Needed div SizeOf(HMODULE)), MAX_MODULES);
    for var I: Integer:= 0 to Found - 1 do
    begin
      var Name: array[0..MAX_PATH] of Char;
      if (GetModuleBaseName(Proc, Mods[I], Name, MAX_PATH) > 0) and SameText(Name, pModule) then
        Exit(True);
    end;
  finally
    CloseHandle(Proc);
  end;
end;

/// <summary>"name pid n" of every process that pWanted accepts.</summary>
function ProcessesThat(const pWanted: TPredicate<TProcessEntry32>): TArray<string>;
begin
  Result:= [];
  var Snap: THandle:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snap = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
  try
    var E: TProcessEntry32:= Default(TProcessEntry32);
    E.dwSize:= SizeOf(E);
    var More: Boolean:= Process32First(Snap, E);
    while More do
    begin
      if pWanted(E) then
        Result:= Result + [Format('%s pid %d', [E.szExeFile, E.th32ProcessID])];
      More:= Process32Next(Snap, E);
    end;
  finally
    CloseHandle(Snap);
  end;
end;

class function TDLBdeGate.UsersOf(const pModule: string): TArray<string>;
begin
  Result:= ProcessesThat(
    function(pEntry: TProcessEntry32): Boolean
    begin
      Result:= Uses32(pEntry.th32ProcessID, pModule);
    end);
end;

class function TDLBdeGate.Running(const pStart: string): TArray<string>;
begin
  Result:= ProcessesThat(
    function(pEntry: TProcessEntry32): Boolean
    begin
      Result:= string(pEntry.szExeFile).StartsWith(pStart, True);
    end);
end;

class function TDLBdeGate.Enter(out pWhy: string; const pLoad: string): IBdeGate;  // dl:ok method-order@6ae4 -- REVIEWED 2026-12-24 SELFLZ26: helper bodies stand before the first caller
begin
  Result:= nil;
  pWhy:= '';
  var Loads: TArray<string>:= Running(pLoad);
  if Loads <> nil then
  begin
    pWhy:= 'SKIP: a data load is running and may use the BDE: ' + string.Join(', ', Loads);
    Exit;
  end;
  var Mutex: THandle:= CreateMutex(nil, False, GATE_NAME);
  if Mutex = 0 then
    RaiseLastOSError;
  var Wait: DWORD:= WaitForSingleObject(Mutex, GATE_WAIT_MS);
  if (Wait <> WAIT_OBJECT_0) and (Wait <> WAIT_ABANDONED) then
  begin
    CloseHandle(Mutex);
    pWhy:= 'SKIP: another BDE test held the gate for 30 minutes';
    Exit;
  end;
  Result:= TBdeGate.Create(Mutex);
  var Users: TArray<string>:= UsersOf(BDE_DLL);
  if Length(Users) > 0 then
  begin
    pWhy:= 'SKIP: the BDE is in use, a test could disturb it: ' + string.Join(', ', Users);
    Result:= nil;
  end;
end;

end.
