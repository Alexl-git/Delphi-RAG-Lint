unit DRagLint.Lint.ScanPool;

/// <summary>2.9: runs the per-file scan of lint-all in several processes and brings their results back whole. A process that cannot
/// start, ends early or hands back less than it took is an error with its name: the run then has no result, never a shorter one.</summary>
/// <remarks>The processes are in a Windows job that ends them when the parent ends, however it ends, and that limits the memory of
/// all of them together. They take the files one by one from a shared counter; which process scans which file is therefore not fixed,
/// and nobody may depend on it.</remarks>

interface

uses
  System.SysUtils,
  Winapi.Windows,
  System.Generics.Collections,
  DRagLint.Core.LintBudget,  // dl:unit DRagLint.Core.LintBudget accepted -- the names of these constants belong to that unit
  DRagLint.Lint.ScanShard;

const
  /// <summary>More project-wide passes than this cannot be handed out.</summary>
  MAX_SCAN_PHASES = 16;
  /// <summary>WaitForMultipleObjects waits for 64 at most; more processes than this bring nothing.</summary>
  MAX_SCAN_PROCESSES = 32;

type
  /// <summary>The kinds of work: a project-wide pass, a file, a part of doc-drift.</summary>
  TScanWork = (swPhase, swFile, swDoc);

  /// <summary>The counters the parent and its scan processes share.</summary>
  /// <remarks>A named mapping. Every member may be used from any process of the run at any time.</remarks>
  TScanBoard = class
  strict private
    type
      TCounters = record
        Taken: Integer; { files handed out }
        Done : Integer; { files finished }
        Last : Integer; { position of the file finished last }
        Stop : Integer; { 1 = take no more files }
        Decls: Integer; { declarations of doc-drift; 0 = nobody has counted them yet }
        Parts: Integer; { parts of doc-drift handed out }
        Phases : Integer; { project-wide passes handed out }
        InPhase: array[0..MAX_SCAN_PHASES - 1] of Integer; { per pass the id of the process that is doing it; 0 = none }
        InHand : array[1..MAX_SCAN_PROCESSES] of Integer; { per process its file: position + 1; 0 = none }
      end;
      PCounters = ^TCounters;
    var
      FMapping : THandle;
      FCounters: PCounters;
  public
    /// <summary>Makes or opens the board.</summary>
    /// <param name="AName">Its name, unique for the run.</param>
    /// <param name="AOwner">True in the parent: make it.</param>
    /// <remarks>An EOSError comes out when Windows refuses.</remarks>
    constructor Create(const AName: string; AOwner: Boolean);
    /// <summary>Closes this end of it.</summary>
    destructor Destroy; override;
    /// <summary>Takes the next file.</summary>
    /// <param name="ACount">How many there are.</param>
    /// <param name="ANumber">The number of the process, from 1.</param>
    /// <returns>Its position in the order of the plan; -1 when all are taken or the run is to stop.</returns>
    function Take(ACount, ANumber: Integer): Integer;
    /// <summary>The file a process has taken and not finished.</summary>
    /// <param name="ANumber">The number of the process, from 1.</param>
    /// <returns>Its position in the order of the plan; -1 = none.</returns>
    function InHand(ANumber: Integer): Integer;
    /// <summary>Is a part of doc-drift left?</summary>
    /// <param name="ADecls">How many declarations there are; 0 when nobody has counted them.</param>
    /// <returns>True also when nobody has counted them.</returns>
    function DocsLeft(out ADecls: Integer): Boolean;
    /// <summary>Takes the next part of doc-drift.</summary>
    /// <param name="ADecls">How many declarations this process counted.</param>
    /// <returns>The number of the part, from 0; -1 when all are taken or the run is to stop.</returns>
    /// <exception cref="EScanShard">Another process counted differently.</exception>
    function TakeDoc(ADecls: Integer): Integer;
    /// <summary>Takes the next project-wide pass.</summary>
    /// <param name="ACount">How many there are.</param>
    /// <returns>Its number, from 0; -1 when all are taken or the run is to stop.</returns>
    function TakePhase(ACount: Integer): Integer;
    /// <summary>Says that this process has finished the pass.</summary>
    /// <param name="APhase">What TakePhase answered.</param>
    procedure PhaseDone(APhase: Integer);
    /// <summary>Is the process doing a project-wide pass?</summary>
    /// <param name="APid">Its id.</param>
    /// <returns>True: it has no file. Once Stop is called it gets none either.</returns>
    function IsInPhase(APid: Cardinal): Boolean;
    /// <summary>Says that a file is finished.</summary>
    /// <param name="APosition">What Take answered.</param>
    /// <param name="ANumber">The number of the process, from 1.</param>
    procedure Finished(APosition, ANumber: Integer);
    /// <summary>Asks every process to take no more files; the one in hand is finished.</summary>
    procedure Stop;
    /// <summary>How many files are finished.</summary>
    /// <param name="ALast">Position of the last one.</param>
    /// <returns>The count.</returns>
    function DoneCount(out ALast: Integer): Integer;
  end;

  /// <summary>What to run.</summary>
  TPoolSetup = record
    /// <summary>Number of processes.</summary>
    Jobs: Integer;
    /// <summary>The program.</summary>
    Exe: string;
    /// <summary>Its arguments, quoted.</summary>
    Arguments: string;
    /// <summary>A new, empty folder of this run; the caller deletes it.</summary>
    Folder: string;
    /// <summary>The files and their order. BoardName is set by the pool.</summary>
    Plan: TScanPlan;
    /// <summary>Limit of the memory all scan processes have together, in bytes; 0 = none.</summary>
    MemoryLimit: Int64;
    /// <summary>Called about five times a second with the number of finished files and the last one.</summary>
    OnProgress: TProc<Integer, string>;
    /// <summary>Asked as often: is the run to stop?</summary>
    StopAsked: TFunc<Boolean>;
  end;

  /// <summary>What came back.</summary>
  TPoolOutcome = record
    /// <summary>Why there is no result; empty = Files is complete, or Stopped.</summary>
    Error: string;
    /// <summary>With Error: the file on which a scan process crashed, and how; Path is empty when no file did it.</summary>
    Fatal: TUnreadSource;
    /// <summary>The rule a process stood still in; no rules when none did. The next try leaves it out.</summary>
    Standstill: TRuleStandstill;
    /// <summary>StopAsked said yes; Files holds what was finished.</summary>
    Stopped: Boolean;
    /// <summary>The scanned files in the order of the plan's FilePaths.</summary>
    Files: TArray<TShardFile>;
    /// <summary>The parts of doc-drift in order, when DocsDone.</summary>
    Docs: TArray<TShardFile>;
    /// <summary>False: doc-drift was not wanted or not done; the caller does it.</summary>
    DocsDone: Boolean;
    /// <summary>As Said, for doc-drift.</summary>
    DocsSaid: TArray<TArray<string>>;
    /// <summary>The project-wide passes in the order of the plan; not complete when Stopped.</summary>
    Phases: TArray<TShardFile>;
    /// <summary>As Said, for them.</summary>
    PhasesSaid: TArray<TArray<string>>;
    /// <summary>One per process.</summary>
    Totals: TArray<TShardTotals>;
    /// <summary>What the checks wrote on stderr, one list per element of Files. A line two processes wrote is there once.</summary>
    Said: TArray<TArray<string>>;
    /// <summary>The most memory the scan processes had together at one moment, in bytes.</summary>
    PeakBytes: Int64;
    /// <summary>2.20: a process ran out of memory in a rule and went on without it; the findings say which one.</summary>
    NoMemory: Boolean;
  end;

const
  /// <summary>The environment variable that makes a lint-all a scan process: folder|number.</summary>
  SCAN_WORKER_ENV = 'DRAGLINT_LINT_SCAN_WORKER';
  /// <summary>Test seam: 'exit/2' ends process 2 after its first piece of work, 'start/2' lets its start fail, 'cut/2' leaves its result
  /// without the end, 'memory/2' lets it ask for memory without end, 'phase/2' lets its project-wide passes raise,
  /// 'file/Unit1.pas' crashes every process that takes this file.</summary>
  SCAN_FAULT_ENV = 'DRAGLINT_TEST_LINT_SCAN_FAULT';
  /// <summary>Declarations in one part of doc-drift.</summary>
  DOC_PART_DECLS = 40;

/// <summary>The plan file of a run.</summary>
/// <param name="AFolder">Its folder.</param>
/// <returns>The path.</returns>
function ScanPlanPath(const AFolder: string): string;

/// <summary>The result file of a process.</summary>
/// <param name="AFolder">The folder of the run.</param>
/// <param name="ANumber">The number of the process, from 1.</param>
/// <returns>The path.</returns>
function ShardResultPath(const AFolder: string; ANumber: Integer): string;

/// <summary>Where a scan process names the rule it stands still in before it ends itself with LINT_EXIT_STANDSTILL.</summary>
/// <param name="AFolder">The folder of the run.</param>
/// <param name="ANumber">The number of the process, from 1.</param>
/// <returns>The path; the file holds TRuleStandstill.Pack in UTF-8.</returns>
function StandstillPath(const AFolder: string; ANumber: Integer): string;

/// <summary>Is this the process a test wants to fail?</summary>
/// <param name="AKind">exit, start, held, cut, memory or phase.</param>
/// <param name="ANumber">The number of the process.</param>
/// <returns>False without the variable SCAN_FAULT_ENV.</returns>
function ScanFaultAsked(const AKind: string; ANumber: Integer): Boolean;

/// <summary>Is this the file a test wants to end the process?</summary>
/// <param name="APath">The file.</param>
/// <returns>False without the variable SCAN_FAULT_ENV.</returns>
function ScanFaultOnFile(const APath: string): Boolean;

/// <summary>Runs the scan and waits for it.</summary>
/// <param name="ASetup">What to run.</param>
/// <returns>The result, or why there is none. Every process has ended.</returns>
/// <remarks>Call from one thread.</remarks>
function RunScanPool(const ASetup: TPoolSetup): TPoolOutcome;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Math,
  DRagLint.Core.Encoding,
  DRagLint.Core.JobObject;

const
  POLL_MS       = 200;
  HELD_MS       = 120000;
  END_WAIT_MS   = 10_000; { for processes that were ended by force }
  KILLED_CODE   = 1;
  TAIL_LINES    = 6;      { of the stderr of a process that failed }
  LIMIT_REACHED = 0.95;
  FATAL_EXIT    = 3;      { the program met an error it could not go on after, and said so }
  STATUS_ERROR  = $C0000000; { Windows ended it: the first code of that kind }
  BYTES_PER_MB  = 1024 * 1024;

type
  TScanProcess = record
    Number: Integer;
    Pid   : DWORD;
    Handle: THandle;
    Said  : string; { the file with its stdout and stderr }
    Ended : Boolean;
  end;

  TScanPool = class
  strict private
    FSetup  : TPoolSetup;
    FJob    : THandle;
    FBoard  : TScanBoard;
    FRuns   : TArray<TScanProcess>;
    FResults: TArray<TShardResult>;
    FOut    : TPoolOutcome;
    FTexts  : TArray<TBytes>;                { what each process wrote }
    FFirstBy: TDictionary<string, Integer>;  { a line, and the process that wrote it first in the order of the report }
    function NameOf(const ARun: TScanProcess): string;
    procedure Fail(const AText: string);
    function MakeJob: Boolean;
    procedure ReadPeak;
    function MemoryNote: string;
    procedure StartOne(var ARun: TScanProcess);
    procedure NoteFatal(const ARun: TScanProcess; ACode: DWORD);
    procedure ReadStandstill(const ARun: TScanProcess);
    procedure Reap(var ARun: TScanProcess);
    procedure EndAll;
    procedure EndPhases;
    procedure Watch;
    procedure Collect;
    function DocParts: Integer;
    function InOrder(AWork: TScanWork; ACount: Integer; const AWhatOf: TFunc<Integer, string>; out ASaid: TArray<TArray<string>>): TArray<TShardFile>;
    function SaidBy(AOwner: Integer; const AItem: TShardFile): TArray<string>;
  public
    constructor Create(const ASetup: TPoolSetup);
    destructor Destroy; override;
    function Run: TPoolOutcome;
  end;

{ TScanBoard }

constructor TScanBoard.Create(const AName: string; AOwner: Boolean);
begin
  inherited Create;
  FMapping:= if AOwner then CreateFileMapping(INVALID_HANDLE_VALUE, nil, PAGE_READWRITE, 0, SizeOf(TCounters), PChar(AName))
    else OpenFileMapping(FILE_MAP_WRITE, False, PChar(AName));
  if FMapping = 0 then RaiseLastOSError;
  FCounters:= MapViewOfFile(FMapping, FILE_MAP_WRITE, 0, 0, SizeOf(TCounters));
  if FCounters = nil then RaiseLastOSError;
end;

destructor TScanBoard.Destroy;
begin
  if FCounters <> nil then UnmapViewOfFile(FCounters);
  if FMapping <> 0 then CloseHandle(FMapping);
  inherited Destroy;
end;

function TScanBoard.Take(ACount, ANumber: Integer): Integer;
begin
  if AtomicCmpExchange(FCounters.Stop, 0, 0) <> 0 then Exit(-1);
  Result:= AtomicIncrement(FCounters.Taken) - 1;
  if Result >= ACount then Result:= -1;
  AtomicExchange(FCounters.InHand[ANumber], Result + 1);
end;

function TScanBoard.InHand(ANumber: Integer): Integer;
begin
  Result:= AtomicCmpExchange(FCounters.InHand[ANumber], 0, 0) - 1;
end;

function TScanBoard.DocsLeft(out ADecls: Integer): Boolean;
begin
  ADecls:= AtomicCmpExchange(FCounters.Decls, 0, 0);
  Result:= (ADecls = 0) or (AtomicCmpExchange(FCounters.Parts, 0, 0) * DOC_PART_DECLS < ADecls);
end;

function TScanBoard.TakeDoc(ADecls: Integer): Integer;
begin
  var Known: Integer:= AtomicCmpExchange(FCounters.Decls, ADecls, 0);
  if (Known <> 0) and (Known <> ADecls) then raise EScanShard.CreateFmt('%d and %d declarations', [Known, ADecls]);
  if AtomicCmpExchange(FCounters.Stop, 0, 0) <> 0 then Exit(-1);
  Result:= AtomicIncrement(FCounters.Parts) - 1;
  if Result * DOC_PART_DECLS >= ADecls then Result:= -1;
end;

function TScanBoard.TakePhase(ACount: Integer): Integer;
begin
  if AtomicCmpExchange(FCounters.Stop, 0, 0) <> 0 then Exit(-1);
  Result:= AtomicIncrement(FCounters.Phases) - 1;
  if Result >= ACount then Exit(-1);
  AtomicExchange(FCounters.InPhase[Result], Integer(GetCurrentProcessId));
end;

procedure TScanBoard.PhaseDone(APhase: Integer);
begin
  AtomicExchange(FCounters.InPhase[APhase], 0);
end;

function TScanBoard.IsInPhase(APid: Cardinal): Boolean;
begin
  Result:= False;
  for var I: Integer:= 0 to MAX_SCAN_PHASES - 1 do
    if AtomicCmpExchange(FCounters.InPhase[I], 0, 0) = Integer(APid) then Exit(True);
end;

procedure TScanBoard.Finished(APosition, ANumber: Integer);
begin
  AtomicExchange(FCounters.InHand[ANumber], 0);
  AtomicExchange(FCounters.Last, APosition);
  AtomicIncrement(FCounters.Done);
end;

procedure TScanBoard.Stop;
begin
  AtomicExchange(FCounters.Stop, 1);
end;

function TScanBoard.DoneCount(out ALast: Integer): Integer;
begin
  Result:= AtomicCmpExchange(FCounters.Done, 0, 0);
  ALast := AtomicCmpExchange(FCounters.Last, 0, 0);
end;

{ ---- names ----------------------------------------------------------------------------------- }

function ScanPlanPath(const AFolder: string): string;
begin
  Result:= TPath.Combine(AFolder, 'plan.bin');
end;

function StandstillPath(const AFolder: string; ANumber: Integer): string;
begin
  Result:= TPath.Combine(AFolder, Format('standstill-%d.txt', [ANumber]));
end;

function ShardResultPath(const AFolder: string; ANumber: Integer): string;
begin
  Result:= TPath.Combine(AFolder, Format('scan%d.bin', [ANumber]));
end;

function ScanFaultAsked(const AKind: string; ANumber: Integer): Boolean;
begin
  Result:= SameText(GetEnvironmentVariable(SCAN_FAULT_ENV), Format('%s/%d', [AKind, ANumber]));
end;

function ScanFaultOnFile(const APath: string): Boolean;
begin
  Result:= SameText(GetEnvironmentVariable(SCAN_FAULT_ENV), 'file/' + ExtractFileName(APath));
end;

{ TScanPool }

constructor TScanPool.Create(const ASetup: TPoolSetup);
begin
  inherited Create;
  FSetup:= ASetup;
  FOut  := Default(TPoolOutcome);
  FFirstBy:= TDictionary<string, Integer>.Create;
end;

destructor TScanPool.Destroy;
begin
  for var Run: TScanProcess in FRuns do
    if Run.Handle <> 0 then CloseHandle(Run.Handle);
  if FJob <> 0 then CloseHandle(FJob);
  FBoard.Free;
  FFirstBy.Free;
  inherited Destroy;
end;

function TScanPool.NameOf(const ARun: TScanProcess): string;
begin
  Result:= Format('scan process %d of %d', [ARun.Number, FSetup.Jobs]);
  if ARun.Pid <> 0 then Result:= Result + Format(' (process id %d)', [ARun.Pid]);
end;

{ The text of a file of the run: this program wrote it, in the encoding of its console output. }
function SaidText(const ABytes: TBytes): string;
begin
  Result:= TEncoding.UTF8.GetString(EnsureUtf8Bytes(ABytes));
end;

{ The last lines a process wrote. }
function TailOf(const ARun: TScanProcess): string;
begin
  Result:= '';
  if not TFile.Exists(ARun.Said) then Exit;
  var Lines: TArray<string>:= SaidText(TFile.ReadAllBytes(ARun.Said)).TrimRight.Split([#13#10, #10]);
  Lines:= Copy(Lines, Max(0, Length(Lines) - TAIL_LINES), TAIL_LINES);
  Result:= string.Join(sLineBreak, Lines).Trim;
  if Result <> '' then Result:= sLineBreak + 'Its last lines:' + sLineBreak + Result;
end;

{ The first error stands; the others follow from it. }
procedure TScanPool.Fail(const AText: string);
begin
  if FOut.Error = '' then FOut.Error:= AText;
end;

function TScanPool.MakeJob: Boolean;
begin
  FJob:= CreateJobObject(nil, nil);
  var Info: TJobObjectExtendedLimitInformation:= Default(TJobObjectExtendedLimitInformation);
  Info.BasicLimitInformation.LimitFlags:= JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
  { The 32-bit engine: a total of 4 GB and more does not fit the field, and Windows refuses a cut-off one. Each process gets its share as its own limit
    then (2.16: a process of it can have 4 GB). }
  {$IFDEF CPU32BITS}
  if FSetup.MemoryLimit > High(NativeUInt) then
  begin
    Info.BasicLimitInformation.LimitFlags:= Info.BasicLimitInformation.LimitFlags or JOB_OBJECT_LIMIT_PROCESS_MEMORY;
    Info.ProcessMemoryLimit:= NativeUInt(Min(FSetup.MemoryLimit div FSetup.Jobs, High(NativeUInt)));
  end
  else
  {$ENDIF}
  if FSetup.MemoryLimit > 0 then
  begin
    Info.BasicLimitInformation.LimitFlags:= Info.BasicLimitInformation.LimitFlags or JOB_OBJECT_LIMIT_JOB_MEMORY;
    Info.JobMemoryLimit:= NativeUInt(FSetup.MemoryLimit);
  end;
  Result:= (FJob <> 0) and SetInformationJobObject(FJob, JobObjectExtendedLimitInformation, @Info, SizeOf(Info));
  if not Result then Fail('the scan processes cannot be tied to this one: ' + SysErrorMessage(GetLastError));
end;

procedure TScanPool.ReadPeak;
begin
  var Info: TJobObjectExtendedLimitInformation:= Default(TJobObjectExtendedLimitInformation);
  var Got: DWORD;
  if QueryInformationJobObject(FJob, JobObjectExtendedLimitInformation, @Info, SizeOf(Info), @Got) then FOut.PeakBytes:= Info.PeakJobMemoryUsed;
end;

procedure TScanPool.StartOne(var ARun: TScanProcess);
var
  Security: TSecurityAttributes;
  Startup : TStartupInfoW;
  Info    : TProcessInformation;
begin
  Security:= Default(TSecurityAttributes);
  Security.nLength:= SizeOf(Security);
  Security.bInheritHandle:= True;
  var Said: THandle:= CreateFile(PChar(ARun.Said), GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, @Security,
    CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
  if Said = INVALID_HANDLE_VALUE then
  begin
    Fail(Format('%s could not be started: %s: %s', [NameOf(ARun), ARun.Said, SysErrorMessage(GetLastError)]));
    Exit;
  end;
  try
    Startup:= Default(TStartupInfoW);
    Startup.cb        := SizeOf(Startup);
    Startup.dwFlags   := STARTF_USESTDHANDLES;
    Startup.hStdInput := 0;
    Startup.hStdOutput:= Said;
    Startup.hStdError := Said;
    var Exe: string:= FSetup.Exe;
    if ScanFaultAsked('start', ARun.Number) then Exe:= Exe + '.not-there';
    var Line: string:= Format('"%s" %s', [Exe, FSetup.Arguments]);
    UniqueString(Line);
    SetEnvironmentVariable(SCAN_WORKER_ENV, PChar(Format('%s|%d', [FSetup.Folder, ARun.Number])));
    try
      { born in the job: a parent that is ended now leaves nothing behind. Suspended for a Windows that cannot do that }
      if not CreateProcessOwnHandles(nil, PChar(Line), CREATE_NO_WINDOW or CREATE_SUSPENDED, Startup, Info, FJob) then
      begin
        Fail(Format('%s could not be started: %s', [NameOf(ARun), SysErrorMessage(GetLastError)]));
        Exit;
      end;
    finally
      SetEnvironmentVariable(SCAN_WORKER_ENV, nil);
    end;
    if ScanFaultAsked('held', ARun.Number) then Sleep(HELD_MS); { a test ends this process now }
    ARun.Handle:= Info.hProcess;
    ARun.Pid   := Info.dwProcessId;
    if IsInJob(Info.hProcess, FJob) or AssignProcessToJobObject(FJob, Info.hProcess) then ResumeThread(Info.hThread)
    else
    begin
      Fail(Format('%s could not be tied to this process: %s', [NameOf(ARun), SysErrorMessage(GetLastError)]));
      TerminateProcess(Info.hProcess, KILLED_CODE);
    end;
    CloseHandle(Info.hThread);
  finally
    CloseHandle(Said);
  end;
end;

{ What to add to the error of a process when all of them have used up their memory. }
function TScanPool.MemoryNote: string;
begin
  ReadPeak;
  Result:= '';
  if (FSetup.MemoryLimit > 0) and (FOut.PeakBytes > FSetup.MemoryLimit * LIMIT_REACHED) then
    Result:= Format(' -- the scan processes reached their limit of %d MB together: use a smaller --jobs', [FSetup.MemoryLimit div BYTES_PER_MB]);
end;

{ A process that crashed with a file in hand: the next try goes without this file. One that ran out of memory or was ended from outside says
  nothing about its file. }
procedure TScanPool.NoteFatal(const ARun: TScanProcess; ACode: DWORD);
begin
  var Position: Integer:= FBoard.InHand(ARun.Number);
  if (Position < 0) or (FOut.Error <> '') or (MemoryNote <> '') then Exit;
  if (ACode <> FATAL_EXIT) and ((ACode < STATUS_ERROR) or (ACode = DWORD(STATUS_CONTROL_C_EXIT))) then Exit;
  FOut.Fatal.Path  := FSetup.Plan.FilePaths[FSetup.Plan.Order[Position]];
  FOut.Fatal.Reason:= Format('a scan process ended with exit code %x on it; the other files were scanned without it', [ACode]);
end;

{ The rule this process stood still in, as it wrote it down. }
procedure TScanPool.ReadStandstill(const ARun: TScanProcess);
begin
  var Path: string:= StandstillPath(FSetup.Folder, ARun.Number); { without it the run fails as for any other exit code }
  if (FOut.Error = '') and TFile.Exists(Path) then TRuleStandstill.Unpack(TFile.ReadAllText(Path, TEncoding.UTF8), FOut.Standstill);
end;

{ A process has ended: its result must be whole. }
procedure TScanPool.Reap(var ARun: TScanProcess);
begin
  ARun.Ended:= True;
  var Code: DWORD:= High(DWORD);
  GetExitCodeProcess(ARun.Handle, Code);
  { the command line turns the 0 of a run that could not read a file into LINT_EXIT_INCOMPLETE }
  var NoMemory: Boolean:= (Code = FATAL_EXIT) and (MemoryNote = '') and TFile.Exists(ShardResultPath(FSetup.Folder, ARun.Number));
  if NoMemory then FOut.NoMemory:= True { its result is whole, or the reading below fails }
  else if (Code <> 0) and (Code <> LINT_EXIT_INCOMPLETE) then
  begin
    if Code = LINT_EXIT_STANDSTILL then ReadStandstill(ARun)
    else NoteFatal(ARun, Code);
    Fail(Format('%s ended with exit code %d before its files were done%s.%s', [NameOf(ARun), Code, MemoryNote, TailOf(ARun)]));
    Exit;
  end;
  try
    FResults[ARun.Number - 1]:= ReadShardResult(ShardResultPath(FSetup.Folder, ARun.Number));
  except
    on E: Exception do Fail(Format('%s handed back no whole result (%s)%s.%s', [NameOf(ARun), E.Message, MemoryNote, TailOf(ARun)]));
  end;
end;

procedure TScanPool.EndAll;
begin
  if FJob <> 0 then TerminateJobObject(FJob, KILLED_CODE);
  for var Run: TScanProcess in FRuns do
    if Run.Handle <> 0 then WaitForSingleObject(Run.Handle, END_WAIT_MS);
end;

{ The run is to stop: a process in the middle of a project-wide pass has no files to hand back, and the pass can take minutes. }
procedure TScanPool.EndPhases;
begin
  for var I: Integer:= 0 to High(FRuns) do
    if not FRuns[I].Ended and FBoard.IsInPhase(FRuns[I].Pid) then
    begin
      TerminateProcess(FRuns[I].Handle, KILLED_CODE);
      WaitForSingleObject(FRuns[I].Handle, END_WAIT_MS);
      FRuns[I].Ended:= True;
    end;
end;

{ Until every process has ended, or one has failed. }
procedure TScanPool.Watch;
begin
  var Told: Integer:= 0;
  while FOut.Error = '' do
  begin
    var Handles: TArray<THandle>:= nil;
    var Which  : TArray<Integer>:= nil;
    for var I: Integer:= 0 to High(FRuns) do
      if not FRuns[I].Ended then
      begin
        Handles:= Handles + [FRuns[I].Handle];
        Which  := Which + [I];
      end;
    if Length(Handles) = 0 then Break;
    var Ready: DWORD:= WaitForMultipleObjects(Length(Handles), @Handles[0], False, POLL_MS);
    if Ready = WAIT_FAILED then Fail('waiting for the scan processes failed: ' + SysErrorMessage(GetLastError))
    else if Ready <> WAIT_TIMEOUT then Reap(FRuns[Which[Ready - WAIT_OBJECT_0]]);
    var Last: Integer;
    var Done: Integer:= FBoard.DoneCount(Last);
    if (Done <> Told) and Assigned(FSetup.OnProgress) then FSetup.OnProgress(Done, FSetup.Plan.FilePaths[FSetup.Plan.Order[Last]]);
    Told:= Done;
    if not FOut.Stopped and Assigned(FSetup.StopAsked) and FSetup.StopAsked() then
    begin
      FOut.Stopped:= True;
      FBoard.Stop;
    end;
    if FOut.Stopped then EndPhases;
  end;
end;

{ The rows of all processes in the order of their indexes, each once. AWhatOf names one for an error. }
function TScanPool.InOrder(AWork: TScanWork; ACount: Integer; const AWhatOf: TFunc<Integer, string>; out ASaid: TArray<TArray<string>>): TArray<TShardFile>;
begin
  Result:= nil;
  ASaid := nil;
  var Items: TArray<TShardFile>;
  var Owner: TArray<Integer>; { the process that did it, from 1 }
  SetLength(Items, ACount);
  SetLength(Owner, ACount);
  for var I: Integer:= 0 to High(FResults) do
  begin
    var Rows: TArray<TShardFile>:= nil;
    case AWork of
      swPhase: Rows:= FResults[I].Phases;
      swFile : Rows:= FResults[I].Files;
      swDoc  : Rows:= FResults[I].Docs;
    end;
    for var Item: TShardFile in Rows do
    begin
      if (Item.Index < 0) or (Item.Index >= ACount) or (Owner[Item.Index] <> 0) then
      begin
        Fail(Format('%s handed back something it was not given', [NameOf(FRuns[I])]));
        Exit;
      end;
      Items[Item.Index]:= Item;
      Owner[Item.Index]:= I + 1;
    end;
  end;
  for var I: Integer:= 0 to ACount - 1 do
    if Owner[I] <> 0 then
    begin
      Result:= Result + [Items[I]];
      ASaid := ASaid + [SaidBy(Owner[I], Items[I])];
    end
    else if not FOut.Stopped then
    begin
      Fail(Format('no scan process handed back %s', [AWhatOf(I)]));
      Exit;
    end;
end;

{ How many parts doc-drift has; -1 when a process did not do its share, or was not to. }
function TScanPool.DocParts: Integer;
begin
  Result:= -1;
  if FOut.Stopped then Exit;
  var Decls: Integer:= FResults[0].Totals.DocDecls;
  for var Item: TShardResult in FResults do
    if (Item.Totals.DocDecls < 0) or (Item.Totals.DocDecls <> Decls) then Exit;
  Result:= (Decls + DOC_PART_DECLS - 1) div DOC_PART_DECLS;
end;

{ In the order of the report: SaidBy counts a line for the first that wrote it. }
procedure TScanPool.Collect;
begin
  SetLength(FTexts, Length(FRuns));
  for var I: Integer:= 0 to High(FRuns) do FTexts[I]:= TFile.ReadAllBytes(FRuns[I].Said);
  FOut.Files:= InOrder(swFile, Length(FSetup.Plan.FilePaths), function(AIndex: Integer): string
    begin
      Result:= FSetup.Plan.FilePaths[AIndex];
    end, FOut.Said);
  FOut.Phases:= InOrder(swPhase, Length(FSetup.Plan.Phases), function(AIndex: Integer): string
    begin
      Result:= FSetup.Plan.Phases[AIndex];
    end, FOut.PhasesSaid);
  var Parts: Integer:= DocParts;
  FOut.DocsDone:= (FOut.Error = '') and (Parts >= 0);
  if FOut.DocsDone then FOut.Docs:= InOrder(swDoc, Parts, function(AIndex: Integer): string
    begin
      Result:= Format('part %d of doc-drift', [AIndex + 1]);
    end, FOut.DocsSaid);
  for var Item: TShardResult in FResults do FOut.Totals:= FOut.Totals + [Item.Totals];
end;

{ What process AOwner wrote while it did the item. A message that a program writes once per run comes from every process: only the first counts. }
function TScanPool.SaidBy(AOwner: Integer; const AItem: TShardFile): TArray<string>;
begin
  Result:= nil;
  if AItem.SaidUpTo <= AItem.SaidFrom then Exit;
  var Part: string:= SaidText(Copy(FTexts[AOwner - 1], AItem.SaidFrom, AItem.SaidUpTo - AItem.SaidFrom));
  for var Line: string in Part.TrimRight.Split([#13#10, #10]) do
  begin
    var First: Integer;
    if not FFirstBy.TryGetValue(Line, First) then
    begin
      First:= AOwner;
      FFirstBy.Add(Line, AOwner);
    end;
    if First = AOwner then Result:= Result + [Line];
  end;
end;

function TScanPool.Run: TPoolOutcome;
begin
  SetLength(FRuns, FSetup.Jobs);
  SetLength(FResults, FSetup.Jobs);
  FSetup.Plan.BoardName:= Format('Local\drag-lint-scan-%d-%s', [GetCurrentProcessId, TGUID.NewGuid.ToString]);
  FBoard:= TScanBoard.Create(FSetup.Plan.BoardName, True);
  WriteScanPlan(ScanPlanPath(FSetup.Folder), FSetup.Plan);
  if not MakeJob then Exit(FOut);
  try
    for var I: Integer:= 0 to High(FRuns) do
    begin
      FRuns[I].Number:= I + 1;
      FRuns[I].Said  := TPath.Combine(FSetup.Folder, Format('scan%d.txt', [I + 1]));
      StartOne(FRuns[I]);
      if FOut.Error <> '' then Break;
    end;
    Watch;
    { a process that got no memory may have left something out instead of ending }
    if (FOut.Error = '') and (MemoryNote <> '') then Fail('the result cannot be trusted' + MemoryNote);
  finally
    EndAll;
  end;
  if FOut.Error = '' then Collect;
  Result:= FOut;
end;

function RunScanPool(const ASetup: TPoolSetup): TPoolOutcome;
begin
  var Pool: TScanPool:= TScanPool.Create(ASetup);
  try
    Result:= Pool.Run;
  finally
    Pool.Free;
  end;
end;

end.
