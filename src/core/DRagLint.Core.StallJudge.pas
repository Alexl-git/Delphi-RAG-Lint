unit DRagLint.Core.StallJudge;

/// <summary>Tells a program that hangs from one that only waits for the processor, when it has shown no sign of life for too long.</summary>
/// <remarks>Both look the same from outside: no output, no processor time, no new status. The difference is in the threads: a thread that
/// is ready to run and does not get a processor is starved by other programs; one that waits for a lock or a pipe is not. No windows, no
/// project units: the plugin, the console and the tests use it.</remarks>

interface

uses
  Winapi.Windows
  ;

type
  /// <summary>Why a program without progress stands still.</summary>
  TStallVerdict = (
    /// <summary>No thread of it wants a processor: it waits for something that does not come.</summary>
    svHung,
    /// <summary>It got processor time enough and still told nothing new: it goes round in a circle.</summary>
    svBusy,
    /// <summary>It wants the processor and hardly gets it: other programs have it.</summary>
    svStarved);

/// <summary>The verdict from the figures of the time without progress.</summary>
/// <param name="pWindowMs">How long there was no progress.</param>
/// <param name="pCpuMs">The processor time it got in that time.</param>
/// <param name="pWantsProcessor">What WantsProcessor says about it.</param>
/// <returns>svHung without a thread that wants to run; else svBusy when it had a quarter of one processor or more, else svStarved.</returns>
function JudgeStall(pWindowMs, pCpuMs: Int64; pWantsProcessor: Boolean): TStallVerdict;

/// <summary>Whether a thread of the program, or of a program it started, is running or ready to run.</summary>
/// <param name="pProcessId">The program at the root.</param>
/// <returns>True when that is so in most of a few looks, about 50 ms apart in all. False when Windows does not tell, and for a program that
/// is gone.</returns>
/// <remarks>Any thread. One look costs a list of all processes, a few milliseconds: ask at the end of a limit, not in a loop.</remarks>
function WantsProcessor(pProcessId: DWORD): Boolean;

/// <summary>The verdict in words, for the end of a sentence about a program that was stopped or is still waited for.</summary>
/// <param name="pVerdict">From JudgeStall.</param>
/// <param name="pCpuMs">The processor time it got while there was no progress.</param>
/// <returns>Such as 'hung: none of its threads asks for the processor (0.0 s used)'.</returns>
function StallVerdictText(pVerdict: TStallVerdict; pCpuMs: Int64): string;

const
  /// <summary>What the status shows while an engine is starved and therefore not stopped.</summary>
  STARVED_NOTE = 'the engine waits for the processor: other programs use it';

implementation

uses
  System.SysUtils
  , System.Math
  ;

const
  SYSTEM_PROCESS_INFORMATION_CLASS = 5; { ntdll: SystemProcessInformation }
  STATUS_INFO_LENGTH_MISMATCH      = NTSTATUS($C0000004);
  FIRST_BUFFER                     = 1024 * 1024;
  MAX_BUFFER                       = 64 * 1024 * 1024;
  { the states of a thread that has a processor or could use one at once }
  THREAD_READY          = 1;
  THREAD_RUNNING        = 2;
  THREAD_STANDBY        = 3;
  THREAD_DEFERRED_READY = 7;
  LOOKS                 = 5;
  LOOK_PAUSE_MS         = 10;
  BUSY_SHARE            = 4;    { a quarter of one processor }
  BUSY_MIN_MS           = 1000;
  MAX_TREE              = 64;

type
  { winternl.h, SYSTEM_PROCESS_INFORMATION and SYSTEM_THREAD_INFORMATION; not in Winapi.Windows. Natural alignment. }
  TSystemThread = record
    KernelTime, UserTime, CreateTime: Int64;
    WaitTime       : DWORD;
    StartAddress   : Pointer;
    ProcessId      : NativeUInt;
    ThreadId       : NativeUInt;
    Priority       : Integer;
    BasePriority   : Integer;
    ContextSwitches: DWORD;
    State          : DWORD;
    WaitReason     : DWORD;
  end;
  PSystemThread = ^TSystemThread;

  TSystemProcess = record
    NextOffset       : DWORD;
    ThreadCount      : DWORD;
    PrivateWorkingSet: Int64;
    HardFaults       : DWORD;
    MostThreads      : DWORD;
    CycleTime        : UInt64;
    CreateTime, UserTime, KernelTime: Int64;
    NameLength       : Word;
    NameMax          : Word;
    NameText         : PWideChar;
    BasePriority     : Integer;
    ProcessId        : NativeUInt;
    ParentId         : NativeUInt;
    HandleCount      : DWORD;
    SessionId        : DWORD;
    ProcessKey       : NativeUInt;
    PeakVirtual, Virtual: NativeUInt;
    PageFaults       : DWORD;
    Sizes            : array[0..8] of NativeUInt; { working sets, pools, page file, private pages }
    Transfers        : array[0..5] of Int64;
  end;
  PSystemProcess = ^TSystemProcess;

function NtQuerySystemInformation(pClass: DWORD; pInfo: Pointer; pLength: DWORD; pNeeded: PDWORD): NTSTATUS; stdcall; external 'ntdll.dll';

function JudgeStall(pWindowMs, pCpuMs: Int64; pWantsProcessor: Boolean): TStallVerdict;
begin
  if not pWantsProcessor then Exit(svHung);
  Result:= if pCpuMs >= Max(pWindowMs div BUSY_SHARE, BUSY_MIN_MS) then svBusy else svStarved;
end;

{ All processes with their threads; nil when Windows does not tell. pBuffer grows as needed. }
function ReadProcesses(var pBuffer: TBytes): PSystemProcess;
begin
  if Length(pBuffer) = 0 then SetLength(pBuffer, FIRST_BUFFER);
  repeat
    var Status: NTSTATUS:= NtQuerySystemInformation(SYSTEM_PROCESS_INFORMATION_CLASS, @pBuffer[0], Length(pBuffer), nil);
    if Status = 0 then Exit(PSystemProcess(@pBuffer[0]));
    if (Status <> STATUS_INFO_LENGTH_MISMATCH) or (Length(pBuffer) >= MAX_BUFFER) then Exit(nil);
    SetLength(pBuffer, Length(pBuffer) * 2);
  until False;
end;

function NextProcess(pEntry: PSystemProcess): PSystemProcess;
begin
  Result:= if pEntry.NextOffset = 0 then nil else PSystemProcess(PByte(pEntry) + pEntry.NextOffset);
end;

function HasReadyThread(pEntry: PSystemProcess): Boolean;
begin
  var Thread: PSystemThread:= PSystemThread(PByte(pEntry) + SizeOf(TSystemProcess));
  for var I: Integer:= 1 to Integer(pEntry.ThreadCount) do
  begin
    if Thread.State in [THREAD_READY, THREAD_RUNNING, THREAD_STANDBY, THREAD_DEFERRED_READY] then Exit(True);
    Inc(Thread);
  end;
  Result:= False;
end;

{ One look at the program and the programs below it. Windows gives a number again, so a child is one only when it is younger. }
function TreeHasReadyThread(pFirst: PSystemProcess; pProcessId: DWORD): Boolean;
var
  Ids  : array[0..MAX_TREE - 1] of NativeUInt;
  Born : array[0..MAX_TREE - 1] of Int64;
  Count: Integer;
  Done : Integer;
  Entry: PSystemProcess;
begin
  Count:= 0;
  Entry:= pFirst;
  while (Entry <> nil) and (Entry.ProcessId <> pProcessId) do Entry:= NextProcess(Entry);
  if Entry = nil then Exit(False);
  if HasReadyThread(Entry) then Exit(True);
  Ids[0] := Entry.ProcessId;
  Born[0]:= Entry.CreateTime;
  Count  := 1;
  Done   := 0;
  while Done < Count do
  begin
    Entry:= pFirst;
    while Entry <> nil do
    begin
      if (Entry.ParentId = Ids[Done]) and (Entry.CreateTime >= Born[Done]) and (Entry.ProcessId <> Ids[Done]) then
      begin
        if HasReadyThread(Entry) then Exit(True);
        if Count < MAX_TREE then
        begin
          Ids[Count] := Entry.ProcessId;
          Born[Count]:= Entry.CreateTime;
          Inc(Count);
        end;
      end;
      Entry:= NextProcess(Entry);
    end;
    Inc(Done);
  end;
  Result:= False;
end;

function WantsProcessor(pProcessId: DWORD): Boolean;
var
  Buffer: TBytes;
begin
  var Ready: Integer:= 0;
  for var Look: Integer:= 1 to LOOKS do
  begin
    if Look > 1 then Winapi.Windows.Sleep(LOOK_PAUSE_MS);
    var First: PSystemProcess:= ReadProcesses(Buffer);
    if First = nil then Exit(False);
    if TreeHasReadyThread(First, pProcessId) then Inc(Ready);
  end;
  Result:= Ready > LOOKS div 2;
end;

function StallVerdictText(pVerdict: TStallVerdict; pCpuMs: Int64): string;
begin
  var Used: string:= Format('%.1f s used', [pCpuMs / MSecsPerSec], TFormatSettings.Invariant);
  case pVerdict of
    svHung: Result:= 'hung: none of its threads asks for the processor (' + Used + ')';
    svBusy: Result:= 'hung: it works in a circle (' + Used + ')';
  else
    Result:= 'not hung: it waits for the processor, which other programs use (' + Used + ')';
  end;
end;

end.
