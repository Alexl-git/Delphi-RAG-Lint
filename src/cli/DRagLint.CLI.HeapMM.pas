unit DRagLint.CLI.HeapMM;

/// <summary>2.1 PARWALK2: the Windows process heap as the memory manager, installed ONLY when the index
/// walk will run extraction workers (--workers N or DRAGLINT_INDEX_WORKERS, capped to the logical
/// processors - 2, above 1).</summary>
/// <remarks>
/// WHY: with the RTL memory manager the extraction workers spend their time in its contention back-off
/// (measured 2026-12-20, DLTester tree: walk 88.6 / 85.8 / 87.7 s at 1 / 4 / 8 workers). The process heap
/// (low-fragmentation heap, per-thread affinity) took the same walk to 36.8 s at 4 workers.
/// POOL (2.11, Win64): the process heap made the resolve pass, which is one thread, slower than the walk had won (own source: 634 s
/// against 545 s of CPU). Blocks up to 1 KB, nearly all of them, therefore come from a pool with free lists per thread: no lock and no
/// call into the heap. A thread hands surplus blocks on in batches, so what the workers make and the writer frees goes round. The memory
/// of the pool is not given back before the process ends, and the lists of a thread that ends are lost (a few MB per worker at most).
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
/// <returns>False on the default path (one worker) and when the switch was refused.</returns>
function HeapMemoryManagerInstalled: Boolean;

/// <summary>Whether an address lies in the block [AStart, AEnd). Every block that is freed or grows is asked, also blocks of the process heap, which
/// Windows may put below the pool.</summary>
/// <param name="AAddress">Address of a memory block.</param>
/// <param name="AStart">First address of the pool; 0 with AEnd = 0: there is no pool.</param>
/// <param name="AEnd">First address behind the pool.</param>
/// <returns>False below AStart and from AEnd on.</returns>
/// <remarks>Compares only: a difference of two addresses would wrap below the pool and end the program with runtime error 215.</remarks>
function AddressWithin(AAddress, AStart, AEnd: NativeUInt): Boolean; inline;  // dl:ok unused-public-symbol@bb2c -- REVIEWED 2026-12-28 INT31: public for its unit test

implementation

{$OVERFLOWCHECKS ON} { also in a program built without them, so that a test of the borders sees a wrap }

uses
  Winapi.Windows;

const
  WORKERS_ENV  = 'DRAGLINT_INDEX_WORKERS';
  WORKERS_FLAG = '--workers';
  ENV_BUF_CHARS = 32;
  CPU_RESERVE  = 2; { TIndexer.SetWorkers keeps this many logical processors free }
  DECIMAL_BASE = 10;
{$IFDEF WIN64}
  STEP        = 16;             { all sizes and addresses of the pool are multiples of it }
  STEP_BITS   = 4;
  MOST_SMALL  = 1024;
  CLASS_LAST  = MOST_SMALL div STEP - 1;
  CHUNK_BITS  = 16;
  CHUNK_BYTES = 1 shl CHUNK_BITS; { holds blocks of one size }
  CHUNK_COUNT = 1 shl 20;       { 64 GB of addresses; memory is taken chunk by chunk }
  POOL_BYTES  = NativeUInt(CHUNK_COUNT) shl CHUNK_BITS;
  BATCH       = 64;             { blocks that go from thread to thread at once }

type
  PFreeBlock = ^TFreeBlock;
  TFreeBlock = record
    Next     : PFreeBlock;
    NextBatch: PFreeBlock;      { of the first block of a batch }
  end;

  { The blocks of one size that a thread has at hand. }
  POwnBlocks = ^TOwnBlocks;
  TOwnBlocks = record
    First     : PFreeBlock;
    Count     : NativeInt;
    Fresh, Top: NativeUInt;     { the part of its newest chunk that was never used }
  end;
{$ENDIF}
var
  GHeap     : THandle;
  GInstalled: Boolean;
{$IFDEF WIN64}
  GPool     : NativeUInt;       { 0: no pool, everything goes to the heap }
  GPoolEnd  : NativeUInt;       { first address behind it; 0: no pool }
  GChunks   : Integer;          { taken so far; may pass CHUNK_COUNT }
  GClassOf  : array[0..CHUNK_COUNT - 1] of Byte;
  GBatches  : array[0..CLASS_LAST] of PFreeBlock;
  GLocks    : array[0..CLASS_LAST] of TRTLSRWLock;  { zero is the free state }

threadvar
  GOwn: array[0..CLASS_LAST] of TOwnBlocks;
{$ENDIF}
function HeapMemoryManagerInstalled: Boolean;
begin
  Result:= GInstalled;
end;

function AddressWithin(AAddress, AStart, AEnd: NativeUInt): Boolean;
begin
  Result:= (AAddress >= AStart) and (AAddress < AEnd);
end;

{$IFDEF WIN64}
function InPool(P: Pointer): Boolean; inline;
begin
  Result:= AddressWithin(NativeUInt(P), GPool, GPoolEnd);
end;

function ClassOf(P: Pointer): Integer; inline;
begin
  Result:= GClassOf[(NativeUInt(P) - GPool) shr CHUNK_BITS];
end;

{ A block when the list of the thread is empty: a batch another thread gave away, else a fresh one. nil: the pool is used up. }
function Refill(AOwn: POwnBlocks; AClass: Integer): Pointer;
begin
  var LSize: NativeUInt:= (AClass + 1) * STEP;
  if (AOwn.Fresh = AOwn.Top) and (GBatches[AClass] <> nil) then
  begin
    AcquireSRWLockExclusive(GLocks[AClass]);
    var LBatch: PFreeBlock:= GBatches[AClass];
    if LBatch <> nil then GBatches[AClass]:= LBatch.NextBatch;
    ReleaseSRWLockExclusive(GLocks[AClass]);
    if LBatch <> nil then
    begin
      AOwn.First:= LBatch.Next;
      AOwn.Count:= BATCH - 1;
      Exit(LBatch);
    end;
  end;
  if AOwn.Fresh = AOwn.Top then
  begin
    if GChunks >= CHUNK_COUNT then Exit(nil);
    var LChunk: Integer:= AtomicIncrement(GChunks) - 1;
    if LChunk >= CHUNK_COUNT then Exit(nil);
    var LStart: NativeUInt:= GPool + NativeUInt(LChunk) shl CHUNK_BITS;
    if VirtualAlloc(Pointer(LStart), CHUNK_BYTES, MEM_COMMIT, PAGE_READWRITE) = nil then Exit(nil);
    GClassOf[LChunk]:= AClass;
    AOwn.Fresh:= LStart;
    AOwn.Top  := LStart + (CHUNK_BYTES div LSize) * LSize;
  end;
  Result:= Pointer(AOwn.Fresh);
  Inc(AOwn.Fresh, LSize);
end;

{ The older half of a list that holds two batches becomes a batch for any thread. }
procedure GiveBatch(AOwn: POwnBlocks; AClass: Integer);
begin
  var LLast: PFreeBlock:= AOwn.First;
  for var I: Integer:= 2 to BATCH do LLast:= LLast.Next;
  var LBatch: PFreeBlock:= LLast.Next;
  LLast.Next:= nil;
  AOwn.Count:= BATCH;
  AcquireSRWLockExclusive(GLocks[AClass]);
  LBatch.NextBatch:= GBatches[AClass];
  GBatches[AClass]:= LBatch;
  ReleaseSRWLockExclusive(GLocks[AClass]);
end;
{$ENDIF}

function HeapGetMem(ASize: NativeInt): Pointer;
begin
{$IFDEF WIN64}
  if (ASize <= MOST_SMALL) and (GPool <> 0) then
  begin
    var LClass: Integer:= (ASize - 1) shr STEP_BITS;
    var LOwn: POwnBlocks:= @GOwn[LClass];
    Result:= LOwn.First;
    if Result <> nil then
    begin
      LOwn.First:= PFreeBlock(Result).Next;
      Dec(LOwn.Count);
      Exit;
    end;
    Result:= Refill(LOwn, LClass);
    if Result <> nil then Exit;
  end;
{$ENDIF}
  Result:= HeapAlloc(GHeap, 0, ASize);
end;

function HeapFreeMem(P: Pointer): Integer;
begin
{$IFDEF WIN64}
  if InPool(P) then
  begin
    var LClass: Integer:= ClassOf(P);
    var LOwn: POwnBlocks:= @GOwn[LClass];
    PFreeBlock(P).Next:= LOwn.First;
    LOwn.First:= P;
    Inc(LOwn.Count);
    if LOwn.Count = 2 * BATCH then GiveBatch(LOwn, LClass);
    Exit(0);
  end;
{$ENDIF}
  Result:= if HeapFree(GHeap, 0, P) then 0 else 1;
end;

{ A block that grows gets more than it asks for, as with the RTL manager: arrays and strings that grow by one element
  would else be copied each time. }
function HeapReallocMem(P: Pointer; ASize: NativeInt): Pointer;
const
  PARTS = 4; { a block shrinks when three of four parts are not used; it grows by one part more }
begin
{$IFDEF WIN64}
  if InPool(P) then
  begin
    var LHas: NativeInt:= (ClassOf(P) + 1) * STEP;
    if (ASize <= LHas) and (ASize > LHas div PARTS) then Exit(P);
    Result:= HeapGetMem(if (ASize > LHas) and (ASize < 2 * LHas) then 2 * LHas else ASize);
    if Result = nil then Exit;
    Move(P^, Result^, if ASize < LHas then ASize else LHas);  // dl:ok manual-min-max@a95e -- REVIEWED 2026-12-28 SPEED311: the memory manager is the first unit and uses no other
    HeapFreeMem(P);
    Exit;
  end;
{$ENDIF}
  var LHeld: NativeInt:= HeapSize(GHeap, 0, P);
  if (ASize <= LHeld) and (ASize > LHeld div 2) then Exit(P);
  Result:= HeapReAlloc(GHeap, 0, P, if ASize > LHeld then ASize + ASize div PARTS else ASize);
end;

function HeapAllocMem(ASize: NativeInt): Pointer;
begin
{$IFDEF WIN64}
  if ASize <= MOST_SMALL then
  begin
    Result:= HeapGetMem(ASize);
    if Result <> nil then FillChar(Result^, ASize, 0);
    Exit;
  end;
{$ENDIF}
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
  N:= GetEnvironmentVariableW(WORKERS_ENV, @Buf[0], ENV_BUF_CHARS);
  if (N = 0) or (N >= ENV_BUF_CHARS) then Exit(-1);
  Result:= ParseCount(@Buf[0]);
end;

{ The worker count TIndexer.SetWorkers will settle on: the flag wins (the CLI copies it into the
  environment), else the environment, else 1; capped to the logical processors - CPU_RESERVE. }
function EffectiveWorkers: Integer;
var
  Info: TSystemInfo;
begin
  Result:= WorkersFromCommandLine;
  if Result < 0 then Result:= WorkersFromEnvironment;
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
{$IFDEF WIN64}
  GPool:= NativeUInt(VirtualAlloc(nil, POOL_BYTES, MEM_RESERVE, PAGE_READWRITE));
  if GPool <> 0 then GPoolEnd:= GPool + POOL_BYTES;
{$ENDIF}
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
