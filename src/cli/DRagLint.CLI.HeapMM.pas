unit DRagLint.CLI.HeapMM;

/// <summary>2.1 PARWALK2: the Windows process heap as the memory manager, installed ONLY when the index
/// walk will run extraction workers (--workers N or DRAGLINT_INDEX_WORKERS, without both AUTO_INDEX_WORKERS
/// for the verb index; capped to the logical processors - 2, above 1).</summary>
/// <remarks>
/// WHY: with the RTL memory manager the extraction workers spend their time in its contention back-off
/// (measured 2026-12-20, DLTester tree: walk 88.6 / 85.8 / 87.7 s at 1 / 4 / 8 workers). The process heap
/// (low-fragmentation heap, per-thread affinity) took the same walk to 36.8 s at 4 workers.
/// ORDER: this unit must be the FIRST unit in drag-lint.dpr, before System.SysUtils, so the switch happens
/// before the first allocation. It uses only Winapi.Windows and reads the command line and the
/// environment through Win32 with stack buffers: no RTL string is made before the decision.
/// SAFETY: the switch is refused (the RTL manager stays) when another unit already replaced the memory
/// manager (EurekaLog's EMemLeaks, FastMM) or when any block is already allocated: a block from one
/// manager must never be freed by the other.
/// DEFAULT PATH: with one worker nothing here runs past the decision; the process is byte for byte the
/// one without this unit.
/// </remarks>

interface

/// <summary>True when this unit installed the process-heap memory manager.</summary>
/// <returns>False with one worker and when the switch was refused.</returns>
function HeapMemoryManagerInstalled: Boolean;

const
  /// <summary>2.10: the extraction workers of an index run that names no number. The walk waits for its one writer
  /// from about four on.</summary>
  AUTO_INDEX_WORKERS = 4;
  /// <summary>The environment variable that holds the number of extraction workers.</summary>
  INDEX_WORKERS_ENV = 'DRAGLINT_INDEX_WORKERS';

implementation

uses
  Winapi.Windows;

const
  WORKERS_FLAG = '--workers';
  INDEX_VERB   = 'index';
  ENV_BUF_CHARS = 32;
  CPU_RESERVE  = 2; { TIndexer.SetWorkers keeps this many logical processors free }
  DECIMAL_BASE = 10;

var
  GHeap     : THandle;
  GInstalled: Boolean;

function HeapMemoryManagerInstalled: Boolean;
begin
  Result:= GInstalled;
end;

function HeapGetMem(ASize: NativeInt): Pointer;
begin
  Result:= HeapAlloc(GHeap, 0, ASize);
end;

function HeapFreeMem(P: Pointer): Integer;
begin
  Result:= if HeapFree(GHeap, 0, P) then 0 else 1;
end;

function HeapReallocMem(P: Pointer; ASize: NativeInt): Pointer;
begin
  Result:= HeapReAlloc(GHeap, 0, P, ASize);
end;

function HeapAllocMem(ASize: NativeInt): Pointer;
begin
  Result:= HeapAlloc(GHeap, HEAP_ZERO_MEMORY, ASize);
end;

function HeapNoLeakRegistry(P: Pointer): Boolean;
begin
  Result:= False;
end;

{ A non-negative decimal at P (stops at the first non-digit); -1 when there is no digit. }
function ParseCount(P: PWideChar): Integer;
begin
  Result:= -1;
  if P = nil then Exit;
  while (P^ >= '0') and (P^ <= '9') do
  begin
    if Result < 0 then Result:= 0;
    if Result < MaxInt div DECIMAL_BASE then Result:= Result * DECIMAL_BASE + (Ord(P^) - Ord('0'));
    Inc(P);
  end;
end;

{ True when the argument at P (ended by a blank or the end) equals AWord. }
function ArgIs(P: PWideChar; const AWord: PWideChar): Boolean;
var
  W: PWideChar;
begin
  W:= AWord;
  while W^ <> #0 do
  begin
    if P^ <> W^ then Exit(False);
    Inc(P);
    Inc(W);
  end;
  Result:= (P^ = #0) or (P^ = ' ') or (P^ = #9) or (P^ = '"');
end;

{ The N of the first "--workers N" on the raw command line; -1 when the flag is not there. Quoting is not
  interpreted: the flag and its number are plain words. }
function WorkersFromCommandLine: Integer;
var
  P: PWideChar;
begin
  Result:= -1;
  P:= GetCommandLineW;
  if P = nil then Exit;
  while P^ <> #0 do
  begin
    if ((P = GetCommandLineW) or ((P - 1)^ = ' ') or ((P - 1)^ = #9)) and ArgIs(P, WORKERS_FLAG) then  // dl:ok pchar-arithmetic@f6ea -- REVIEWED 2026-12-20 PARWALK2: the raw command line before the first allocation: no string type may be made yet; P > the buffer start is checked first
    begin
      Inc(P, Length(WORKERS_FLAG));
      while (P^ = ' ') or (P^ = #9) do Inc(P);
      Exit(ParseCount(P));
    end;
    Inc(P);
  end;
end;

function WorkersFromEnvironment: Integer;
var
  Buf: array[0..ENV_BUF_CHARS - 1] of WideChar;
  N  : DWORD;
begin
  N:= GetEnvironmentVariableW(INDEX_WORKERS_ENV, @Buf[0], ENV_BUF_CHARS);
  if (N = 0) or (N >= ENV_BUF_CHARS) then Exit(-1);
  Result:= ParseCount(@Buf[0]);
end;

{ True when the first argument is the verb index. }
function IsIndexRun: Boolean;
var
  P     : PWideChar;
  Quoted: Boolean;
begin
  P:= GetCommandLineW;
  if P = nil then Exit(False);
  Quoted:= False;
  while (P^ <> #0) and (Quoted or ((P^ <> ' ') and (P^ <> #9))) do
  begin
    if P^ = '"' then Quoted:= not Quoted;
    Inc(P);
  end;
  while (P^ = ' ') or (P^ = #9) do Inc(P);
  Result:= ArgIs(P, INDEX_VERB);
end;

{ The worker count TIndexer.SetWorkers will settle on: the flag wins (the CLI copies it into the
  environment), else the environment, else AUTO_INDEX_WORKERS for an index run and 1 for any other;
  capped to the logical processors - CPU_RESERVE. }
function EffectiveWorkers: Integer;
var
  Info: TSystemInfo;
begin
  Result:= WorkersFromCommandLine;
  if Result < 0 then Result:= WorkersFromEnvironment;
  if (Result < 0) and IsIndexRun then Result:= AUTO_INDEX_WORKERS;
  if Result < 1 then Exit(1);
  GetSystemInfo(Info);
  if Result > Integer(Info.dwNumberOfProcessors) - CPU_RESERVE then
    Result:= Integer(Info.dwNumberOfProcessors) - CPU_RESERVE;
  if Result < 1 then Result:= 1;
end;

{ True when no block is allocated by the RTL manager yet. }
function NothingAllocated: Boolean;
var
  S: TMemoryManagerState;
  I: Integer;
begin
  GetMemoryManagerState(S);
  Result:= (S.AllocatedMediumBlockCount = 0) and (S.AllocatedLargeBlockCount = 0);
  for I:= Low(S.SmallBlockTypeStates) to High(S.SmallBlockTypeStates) do
    if S.SmallBlockTypeStates[I].AllocatedBlockCount <> 0 then Exit(False);
end;

procedure InstallIfWorkers;
var
  MM: TMemoryManagerEx;
begin
  if EffectiveWorkers <= 1 then Exit;
  if IsMemoryManagerSet or not NothingAllocated then Exit;
  GHeap:= GetProcessHeap;
  if GHeap = 0 then Exit;
  MM.GetMem                   := HeapGetMem;
  MM.FreeMem                  := HeapFreeMem;
  MM.ReallocMem               := HeapReallocMem;
  MM.AllocMem                 := HeapAllocMem;
  MM.RegisterExpectedMemoryLeak  := HeapNoLeakRegistry;
  MM.UnregisterExpectedMemoryLeak:= HeapNoLeakRegistry;
  SetMemoryManager(MM);
  GInstalled:= True;
end;

initialization
  InstallIfWorkers;

end.
