unit DRagLint.CLI.LintJobs;

/// <summary>2.9: lint-all --jobs. How many processes scan the files, the parent's side of the scan, and the side of the scan process.
/// The processes themselves are the business of DRagLint.Lint.ScanPool.</summary>
/// <remarks>A scan process is this program with the arguments of the run and the variable SCAN_WORKER_ENV. It does what the run does up
/// to the per-file scan, takes its files from the shared counter, writes what it found and ends; it prints no report. Everything a check
/// leaves behind for later parts of the run has to be in TShardFile or TShardTotals.</remarks>

interface

uses
  System.Generics.Collections,
  System.SysUtils,
  DRagLint.CLI.Common,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,
  DRagLint.Doc.Facts,
  DRagLint.Lint.Linter,
  DRagLint.Lint.PhaseTimer,
  DRagLint.Lint.ScanShard;

type
  /// <summary>Which file the per-file scan takes next.</summary>
  IScanFeed = interface
    ['{5B0D7F0A-7A0F-4C7B-9A59-0C2E4F6A2901}']
    /// <summary>Takes the next file; the one before it is finished.</summary>
    /// <param name="AIndex">Its index among the files of the run.</param>
    /// <returns>False when there is none.</returns>
    function Next(out AIndex: Integer): Boolean;
  end;

  /// <summary>The side of a scan process.</summary>
  ILintWorker = interface(IScanFeed)
    ['{5B0D7F0A-7A0F-4C7B-9A59-0C2E4F6A2902}']
    /// <summary>The files of the run as the parent listed them.</summary>
    /// <returns>All of them, not only those of this process.</returns>
    function FilePaths: TArray<string>;
    /// <summary>The rule ids named by review markers, as the parent found them.</summary>
    /// <returns>Rule ids.</returns>
    function MarkedRules: TArray<string>;
    /// <summary>Call it when everything is ready, before the first Next.</summary>
    /// <param name="AFindings">Where the scan collects; emptied after each file.</param>
    /// <param name="ALinter">Whose exception harvest is handed over.</param>
    procedure StartScan(const AFindings: TList<TLintFinding>; const ALinter: TLinter);
    /// <summary>After StartScan, before the first Next: does the project-wide passes no other process has taken.</summary>
    /// <param name="ARun">Does the pass of that name and returns its findings.</param>
    /// <remarks>They are long and in one piece, so they come before the files. When one raises, the parent does it itself.</remarks>
    procedure DoPhases(const ARun: TFunc<string, TArray<TLintFinding>>);
    /// <summary>After the files: does doc-drift together with the other processes, part by part.</summary>
    /// <param name="AStore">The store of the run.</param>
    /// <param name="AOpts">The render options of the run.</param>
    /// <remarks>Without this call, and when it fails here, the parent does doc-drift itself.</remarks>
    procedure ScanDocs(const AStore: ISymbolStore; const AOpts: TDocFactsRenderOptions);
    /// <summary>Writes the end of the result.</summary>
    /// <param name="ASlots">The time of the check slots.</param>
    /// <param name="AAppendTicks">Ticks spent collecting findings.</param>
    /// <param name="AAnyRule">False when no rule of the run looks at single files.</param>
    procedure Finish(const ASlots: TArray<TShardSlot>; AAppendTicks: Int64; AAnyRule: Boolean);
  end;

  /// <summary>What the parent gets from a scan in several processes, beside the findings.</summary>
  TPooledScan = record
    /// <summary>Why there is no result; the run then ends with an error.</summary>
    Error: string;
    /// <summary>Files that were scanned when a stand-down stopped the scan; -1 = all of them.</summary>
    StoppedAt: Integer;
    /// <summary>The time of the check slots, all processes together.</summary>
    Slots: TArray<TShardSlot>;
    /// <summary>Ticks spent collecting findings.</summary>
    AppendTicks: Int64;
    /// <summary>False when no rule of the run looks at single files.</summary>
    AnyRule: Boolean;
    /// <summary>The processes have done doc-drift too: TakeOverDocs has the findings.</summary>
    DocsDone: Boolean;
    /// <summary>For TakeOverDocs.</summary>
    Docs: TArray<TShardFile>;
    /// <summary>For TakeOverDocs.</summary>
    DocsSaid: TArray<TArray<string>>;
    /// <summary>For TakeOverPhase: the names of the project-wide passes.</summary>
    PhaseNames: TArray<string>;
    /// <summary>For TakeOverPhase.</summary>
    Phases: TArray<TShardFile>;
    /// <summary>For TakeOverPhase.</summary>
    PhasesSaid: TArray<TArray<string>>;
  end;

const
  /// <summary>The project-wide passes a scan process can do; the names are those of the phases of the run.</summary>
  PHASE_PROJECT_RULES = 'project-rules';
  /// <summary>As PHASE_PROJECT_RULES.</summary>
  PHASE_TAINT = 'taint';
  /// <summary>The class metrics.</summary>
  PHASE_CLASS_METRICS = 'class-metrics';
  /// <summary>missing-doc.</summary>
  PHASE_MISSING_DOC = 'missing-doc';
  /// <summary>The checks of the rule lanes that look at the whole project.</summary>
  PHASE_V151_PROJECT = 'v151 project checks';
  /// <summary>duplicate-code, over all files at once.</summary>
  PHASE_DUPLICATE_CODE = 'duplicate-code';
  /// <summary>interface-reference-cycle, over all files at once.</summary>
  PHASE_INTERFACE_CYCLES = 'interface-cycles';
  /// <summary>MB of source whose parse trees lint-all keeps from one project-wide pass to the next: a small project is not parsed
  /// again, and the trees of a large library are 2 GB.</summary>
  KEPT_BETWEEN_PHASES_MB = 64;

/// <summary>Gives the parse trees back when there are more than KEPT_BETWEEN_PHASES_MB of source, and says under DRAGLINT_PROFILE how
/// much memory this process holds then.</summary>
/// <param name="AName">The pass that is over; empty: no line.</param>
procedure PassIsOver(const AName: string);

/// <summary>The feed of a scan in this process: every file in order.</summary>
/// <param name="ACount">How many files; 0 when other processes have scanned them.</param>
/// <returns>The feed.</returns>
function FilesInOrder(ACount: Integer): IScanFeed;

/// <summary>The progress lines of the scan: `lint-all: [12/300] 3% uName.pas`. The IDE plug-in reads the percentage.</summary>
/// <param name="ASilent">True: write nothing.</param>
/// <param name="ATotal">How many files.</param>
/// <param name="AScanPct">The percentage at the end of the scan.</param>
/// <returns>To be called with the number of finished files and the last one; it writes for the first and the last file and for each new percent.</returns>
function ScanProgressLines(ASilent: Boolean; ATotal, AScanPct: Integer): TProc<Integer, string>;

/// <summary>Was this program started as a scan process?</summary>
/// <returns>Its side of the scan; nil in every other run.</returns>
/// <exception cref="EScanShard">The plan of the run cannot be read.</exception>
function LintWorkerOfThisProcess: ILintWorker;

/// <summary>How many processes scan the files.</summary>
/// <param name="AArgs">--jobs of the run; without it the number follows from the files, the processors and the free memory.</param>
/// <param name="AFiles">How many files there are.</param>
/// <param name="ANote">Why it is fewer than asked, for stderr; empty when it is not, and when nobody asked for a number.</param>
/// <returns>1 = this process scans; never more than there are files.</returns>
/// <remarks>1 for a run that repairs, and for a run inside another verb. Fewer than asked when the free memory does not hold them.
/// Without --jobs: one process per AUTO_FILES files, at most AUTO_MAX, and a quarter of the processors stays free; so a small project
/// is scanned by this process as before. DRAGLINT_LINT_JOBS replaces AUTO_MAX (1 = always one process).</remarks>
function LintJobsFor(const AArgs: TArgs; AFiles: Integer; out ANote: string): Integer;

/// <summary>Is the value of --jobs one that lint-all takes?</summary>
/// <param name="AArgs">The arguments.</param>
/// <returns>The refusal; empty when it is, or when there is none.</returns>
function LintJobsRefusal(const AArgs: TArgs): string;

/// <summary>Scans the files in AJobs processes and takes over all they found, as if this process had scanned them in order.</summary>
/// <param name="AJobs">What LintJobsFor answered.</param>
/// <param name="APlan">FilePaths; MarkedRules; Phases = the project-wide passes the run needs, of the PHASE_ names and in the order of the run.
/// The rest is set here.</param>
/// <param name="AFindings">Receives the findings, in the order of the files.</param>
/// <param name="ALinter">Receives the exception harvest.</param>
/// <param name="ATimer">Receives processor time, number of processes and memory.</param>
/// <param name="AOnProgress">Called with the number of finished files and the last one.</param>
/// <returns>The rest, or the error.</returns>
function ScanInProcesses(AJobs: Integer; const APlan: TScanPlan; const AFindings: TList<TLintFinding>;
  const ALinter: TLinter; const ATimer: ILintPhaseTimer; const AOnProgress: TProc<Integer, string>): TPooledScan;

/// <summary>Takes over what a scan process found in a project-wide pass, as if this process had done it now.</summary>
/// <param name="AScan">The result of ScanInProcesses; an empty one for a run with one process.</param>
/// <param name="AName">A PHASE_ name.</param>
/// <param name="AFindings">The findings, in the order of the pass.</param>
/// <returns>False: no process has done it, the caller does.</returns>
function TakeOverPhase(const AScan: TPooledScan; const AName: string; out AFindings: TArray<TLintFinding>): Boolean;

/// <summary>Takes over what the processes found in doc-drift, as if this process had done it now.</summary>
/// <param name="AScan">The result of ScanInProcesses, with DocsDone.</param>
/// <returns>The findings, in the order of RunDocDrift.</returns>
function TakeOverDocs(const AScan: TPooledScan): TArray<TLintFinding>;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Math,
  System.StrUtils,
  Winapi.PsAPI,
  Winapi.Windows,
  DRagLint.CLI.RuleWatch,
  DRagLint.CLI.Support,
  DRagLint.Core.ControlChannel,
  DRagLint.Core.DirWalk,
  DRagLint.Diagnostics.ParseCache,
  DRagLint.Core.Encoding,  // dl:ok uses-global-census@b0d0 -- REVIEWED 2026-12-26 LINTSPEED29-B: the hook of the shared reader; the scan process sets it once, as the run does
  DRagLint.Doc.Drift,
  DRagLint.Lint.DocRules,
  DRagLint.Lint.RuleGuard,
  DRagLint.Lint.ScanPool,  // dl:ok uses-global-census@04ab -- REVIEWED 2026-12-26 LINTSPEED29-B: the parts and the environment variable of the pool; each has one place, the unit that runs it
  DRagLint.Lint.SchemaRules,
  DRagLint.Lint.SharedScope,
  DRagLint.V220.TypedFacts;

const
  SCAN_DIR_PREFIX = 'drag-lint-scan-'; { SweepDeadOwnerDirs: prefix, process id, '_', anything }
  { Memory of one scan process: what is planned for it, and what all together may use at most per process. }
  PLAN_MB         = 1536;
  LIMIT_MB        = 2048;
  { doc-drift remembers what it reads from the index. A scan process forgets it when that much has been added. }
  DOC_MEMO_MB     = 384;
  { what stays free for this process and the rest of the computer }
  RESERVE_MB      = 2048;
  { without --jobs: files per process (the start of one costs about as much as a few files), the most, and the part of the processors that stays free }
  AUTO_FILES      = 40;
  AUTO_MAX        = 8;
  AUTO_FREE_PART  = 4;
  AUTO_ENV        = 'DRAGLINT_LINT_JOBS'; { AUTO_MAX }
  TEST_LIMIT_ENV  = 'DRAGLINT_TEST_LINT_SCAN_MB'; { test seam: LIMIT_MB }
  TEST_FREE_ENV   = 'DRAGLINT_TEST_AVAIL_PHYS_MB'; { test seam: the free memory }
  BYTES_PER_MB    = 1024 * 1024;
  FAULT_EXIT      = 9;
  FAULT_CRASH     = $C00000FD; { what Windows answers for a stack overflow }
  MAX_TRIES       = 4; { more files than three that end a process: the program is broken, not the files }
  NO_MEMORY_EXIT  = 8;
  FAULT_BLOCK     = 64 * BYTES_PER_MB;
  { they are about the report, or the parent has done it already; the second list takes a value }
  PARENT_FLAGS: array[0..0] of string = ('--timings');
  PARENT_VALUES: array[0..4] of string = ('--jobs', '--reindex-limit', '--changed-since', '--output', '--notices-file');

type
  TInOrder = class(TInterfacedObject, IScanFeed)
  strict private
    FCount: Integer;
    FNext : Integer;
  public
    constructor Create(ACount: Integer);
    function Next(out AIndex: Integer): Boolean;
  end;

  TLintWorker = class(TInterfacedObject, IScanFeed, ILintWorker)
  strict private
    FFolder  : string;
    FNumber  : Integer;
    FPlan    : TScanPlan;
    FBoard   : TScanBoard;
    FWriter  : TShardWriter;
    FFindings: TList<TLintFinding>;
    FLinter  : TLinter;
    FUnread  : TArray<TUnreadSource>; { of the file in hand }
    FPosition: Integer;               { of the file in hand; -1 = none }
    FSkips   : Integer;               { what the lists held when the file was taken }
    FSites   : Integer;
    FCands   : Integer;
    FDocDecls: Integer; { as TShardTotals.DocDecls }
    FDocCpu  : Double;
    FPhaseCpu: Double;
    FSaidFrom: Int64;
    procedure Open;
    function Closed(AIndex: Integer; const AFindings: TArray<TLintFinding>): TShardFile;
    procedure CloseFile;
    function LeftOut(const APath: string): Boolean;
    procedure PlantedFault;
    function PhaseFindings(const AName: string; const ARun: TFunc<string, TArray<TLintFinding>>): TArray<TLintFinding>;
  public
    constructor Create(const AFolder: string; ANumber: Integer);
    destructor Destroy; override;
    function Next(out AIndex: Integer): Boolean;
    function FilePaths: TArray<string>;
    function MarkedRules: TArray<string>;
    procedure StartScan(const AFindings: TList<TLintFinding>; const ALinter: TLinter);
    procedure DoPhases(const ARun: TFunc<string, TArray<TLintFinding>>);
    procedure ScanDocs(const AStore: ISymbolStore; const AOpts: TDocFactsRenderOptions);
    procedure Finish(const ASlots: TArray<TShardSlot>; AAppendTicks: Int64; AAnyRule: Boolean);
  end;

{ TInOrder }

constructor TInOrder.Create(ACount: Integer);
begin
  inherited Create;
  FCount:= ACount;
end;

function TInOrder.Next(out AIndex: Integer): Boolean;
begin
  AIndex:= FNext;
  Inc(FNext);
  Result:= AIndex < FCount;
end;

function FilesInOrder(ACount: Integer): IScanFeed;
begin
  Result:= TInOrder.Create(ACount);
end;

function ScanProgressLines(ASilent: Boolean; ATotal, AScanPct: Integer): TProc<Integer, string>;
begin
  var LastPct: Integer:= -1;
  Result:= procedure(ADone: Integer; APath: string)
    begin
      if ASilent then Exit;
      var Pct: Integer:= (ADone * AScanPct) div Max(1, ATotal);
      if (Pct = LastPct) and (ADone <> 1) and (ADone <> ATotal) then Exit;
      Writeln(ErrOutput, Format('lint-all: [%d/%d] %d%% %s', [ADone, ATotal, Pct, ExtractFileName(APath)]));  // dl:ok writeln-in-source@098b -- REVIEWED 2026-12-26 LINTSPEED29-B: this is the output of the command line program itself, on stderr where the report does not go; there is no logger
      Flush(ErrOutput);
      LastPct:= Pct;
    end;
end;

{ The memory of this process in bytes: now, and the most it has had. 0 when Windows does not say. }
function MemoryOfThisProcess(out APeak: Int64): Int64;
begin
  var Counters: TProcessMemoryCounters:= Default(TProcessMemoryCounters);
  Counters.cb:= SizeOf(Counters);
  if not GetProcessMemoryInfo(GetCurrentProcess, @Counters, SizeOf(Counters)) then Counters:= Default(TProcessMemoryCounters);
  APeak := Counters.PeakPagefileUsage;
  Result:= Counters.PagefileUsage;
end;

procedure PassIsOver(const AName: string);
begin
  TAstParseCache.ClearAbove(StrToIntDef(GetEnvironmentVariable('DRAGLINT_TEST_KEPT_TREES_MB'), KEPT_BETWEEN_PHASES_MB));
  if (AName = '') or (GetEnvironmentVariable('DRAGLINT_PROFILE') = '') then Exit;
  var Peak: Int64;
  var Now: Int64:= MemoryOfThisProcess(Peak);
  Writeln(ErrOutput, Format('    memory after %s: private %d MB, most so far %d MB', [AName, Now div BYTES_PER_MB, Peak div BYTES_PER_MB]));  // dl:ok writeln-in-source@a49f -- REVIEWED 2026-12-28 SPEED312: a line of the profile, on stderr as its other lines
end;

{ TLintWorker }

{ Where stderr stands: the parent gave this process a file for it. }
function SaidSoFar: Int64;
begin
  Flush(Output);
  Flush(ErrOutput);
  if not GetFileSizeEx(GetStdHandle(STD_ERROR_HANDLE), Result) then RaiseLastOSError;
end;

constructor TLintWorker.Create(const AFolder: string; ANumber: Integer);
begin
  inherited Create;
  FFolder  := AFolder;
  FNumber  := ANumber;
  FPosition:= -1;
  FDocDecls:= -1;
  FPlan    := ReadScanPlan(ScanPlanPath(AFolder));
  FBoard   := TScanBoard.Create(FPlan.BoardName, False);
end;

destructor TLintWorker.Destroy;
begin
  FWriter.Free;
  FBoard.Free;
  inherited Destroy;
end;

function TLintWorker.FilePaths: TArray<string>;
begin
  Result:= FPlan.FilePaths;
end;

function TLintWorker.MarkedRules: TArray<string>;
begin
  Result:= FPlan.MarkedRules;
end;

var
  GPriorErrorProc: procedure(AErrorCode: Byte; AErrorAddr: Pointer);

{ A scan process without memory ends. An exception would be caught by the guard of a rule or of a declaration, and the result would be
  another one than that of a run with one process. }
procedure EndWithoutMemory(AErrorCode: Byte; AErrorAddr: Pointer);
begin
  if AErrorCode = Byte(reOutOfMemory) then TerminateProcess(GetCurrentProcess, NO_MEMORY_EXIT);  // dl:ok halt-in-library@09f8 -- REVIEWED 2026-12-26 LINTSPEED29-B: a scan process owns nothing but its result file; the parent sees the exit code and reports it by name
  GPriorErrorProc(AErrorCode, AErrorAddr);
end;

procedure TLintWorker.StartScan(const AFindings: TList<TLintFinding>; const ALinter: TLinter);
begin
  FFindings:= AFindings;
  FLinter  := ALinter;
  GPriorErrorProc:= ErrorProc;
  ErrorProc:= EndWithoutMemory;
  { the parent reports it, in the order of the files }
  OnUnreadableSource:= procedure(APath, AReason: string)
    begin
      var Source: TUnreadSource;
      Source.Path  := APath;
      Source.Reason:= AReason;
      FUnread:= FUnread + [Source];
    end;
  FWriter:= TShardWriter.Create(ShardResultPath(FFolder, FNumber));
end;

procedure TLintWorker.PlantedFault;
begin
  if ScanFaultAsked('exit', FNumber) then TerminateProcess(GetCurrentProcess, FAULT_EXIT);  // dl:ok halt-in-library@ae35 -- REVIEWED 2026-12-26 LINTSPEED29-B: a scan process owns nothing but its result file; the parent sees the exit code and reports it by name
  if not ScanFaultAsked('memory', FNumber) then Exit;
  var Blocks: TArray<TBytes>:= nil;
  for var I: Integer:= 1 to MaxInt do { until Windows gives no more }
  begin
    var Block: TBytes;
    SetLength(Block, FAULT_BLOCK);
    Blocks:= Blocks + [Block];
  end;
end;

{ Remembers what the lists hold before the next piece of work. }
procedure TLintWorker.Open;
begin
  FSkips:= Length(RuleSkips);
  ResetUndecidedSites;
  FSaidFrom:= SaidSoFar;
  FSites:= Length(FLinter.ExcSites);
  FCands:= Length(FLinter.ExcCandidates);
end;

{ The piece of work since Open with all it left behind. }
function TLintWorker.Closed(AIndex: Integer; const AFindings: TArray<TLintFinding>): TShardFile;
begin
  Result:= Default(TShardFile);
  Result.Index        := AIndex;
  Result.Findings     := AFindings;
  Result.RuleSkips    := Copy(RuleSkips, FSkips, MaxInt);
  Result.Unread       := FUnread;
  Result.ExcSites     := Copy(FLinter.ExcSites, FSites, MaxInt);
  Result.ExcCandidates:= Copy(FLinter.ExcCandidates, FCands, MaxInt);
  Result.Withheld     := UndecidedSites;
  Result.OtherIndexes := OtherIndexUses;
  Result.SaidFrom     := FSaidFrom;
  Result.SaidUpTo     := SaidSoFar;
  FUnread:= nil;
end;

function TLintWorker.PhaseFindings(const AName: string; const ARun: TFunc<string, TArray<TLintFinding>>): TArray<TLintFinding>;
begin
  if ScanFaultAsked('phase', FNumber) then raise EScanShard.Create('a test asked for it');
  Result:= ARun(AName);
end;

procedure TLintWorker.DoPhases(const ARun: TFunc<string, TArray<TLintFinding>>);
begin
  var Cpu: Double:= CpuSecondsNow;
  var Phase: Integer:= FBoard.TakePhase(Length(FPlan.Phases));
  while Phase >= 0 do
  begin
    var Found: TArray<TLintFinding>:= nil;
    var Undone: Boolean:= False;
    Open;
    try
      Found:= PhaseFindings(FPlan.Phases[Phase], ARun);
    except
      on Exception do Undone:= True; { the parent does it itself, and there the rule guard names the error }
    end;
    PassIsOver(FPlan.Phases[Phase]);
    var Item: TShardFile:= Closed(Phase, Found);
    Item.Undone:= Undone;
    FWriter.AddPhase(Item);
    FBoard.PhaseDone(Phase);
    PlantedFault;
    Phase:= FBoard.TakePhase(Length(FPlan.Phases));
  end;
  TAstParseCache.Clear; { 2.12: the files come next, and each of them is given back when it is done }
  FPhaseCpu:= CpuSecondsNow - Cpu;
end;

{ Hands over the file in hand with all it left behind. }
procedure TLintWorker.CloseFile;
begin
  if FPosition < 0 then Exit;
  FWriter.Add(Closed(FPlan.Order[FPosition], FFindings.ToArray));
  FFindings.Clear;
  FBoard.Finished(FPosition, FNumber);
  FPosition:= -1;
  PlantedFault;
end;

{ A file that ended a process of an earlier try is named and not looked at. }
function TLintWorker.LeftOut(const APath: string): Boolean;
begin
  Result:= False;
  for var Source: TUnreadSource in FPlan.Fatal do
    if SameText(Source.Path, APath) then
    begin
      FUnread:= FUnread + [Source];
      CloseFile;
      Exit(True);
    end;
end;

function TLintWorker.Next(out AIndex: Integer): Boolean;
begin
  CloseFile;
  repeat
    FPosition:= FBoard.Take(Length(FPlan.Order), FNumber);
    Result:= FPosition >= 0;
    if not Result then Exit;
    AIndex:= FPlan.Order[FPosition];
    Open;
  until not LeftOut(FPlan.FilePaths[AIndex]);
  if ScanFaultOnFile(FPlan.FilePaths[AIndex]) then TerminateProcess(GetCurrentProcess, FAULT_CRASH);  // dl:ok halt-in-library@7ce0 -- REVIEWED 2026-12-27 R6: a scan process on the order of a test (SCAN_FAULT_ENV); it must end as after a crash
end;

procedure TLintWorker.ScanDocs(const AStore: ISymbolStore; const AOpts: TDocFactsRenderOptions);
begin
  var Count: Integer;
  if not FBoard.DocsLeft(Count) then
  begin
    FDocDecls:= Count;
    Exit;
  end;
  var Cpu: Double:= CpuSecondsNow;
  var Peak: Int64;
  TDocDrift.BeginRunMemo;
  var Floor: Int64:= MemoryOfThisProcess(Peak);
  try
    try
      Open;
      var Decls: TArray<TSymbol>:= DocumentedPublicDecls(AStore);
      var Part: Integer:= FBoard.TakeDoc(Length(Decls));
      while Part >= 0 do
      begin
        var Found: TDocDriftPart:= TDocLintRules.DocDriftPart(AStore, AOpts, Copy(Decls, Part * DOC_PART_DECLS, DOC_PART_DECLS));
        var Item: TShardFile:= Closed(Part, Found.Findings);
        Item.StaleFiles:= Found.StaleFiles;
        Item.StaleDecls:= Found.StaleDecls;
        FWriter.AddDoc(Item);
        if MemoryOfThisProcess(Peak) - Floor > DOC_MEMO_MB * BYTES_PER_MB then
        begin
          TDocDrift.BeginRunMemo; { a new one: what is asked again is read again }
          Floor:= MemoryOfThisProcess(Peak);
        end;
        Open;
        Part:= FBoard.TakeDoc(Length(Decls));
      end;
      FDocDecls:= Length(Decls);
    except
      on Exception do FDocDecls:= -1; { the parent does doc-drift itself, and there the rule guard names the error }
    end;
  finally
    TDocDrift.EndRunMemo;
  end;
  FDocCpu:= CpuSecondsNow - Cpu;
end;

procedure TLintWorker.Finish(const ASlots: TArray<TShardSlot>; AAppendTicks: Int64; AAnyRule: Boolean);
begin
  if ScanFaultAsked('cut', FNumber) then
  begin
    FreeAndNil(FWriter);
    Exit;
  end;
  var Totals: TShardTotals:= Default(TShardTotals);
  Totals.DocDecls   := FDocDecls;
  Totals.DocSeconds := FDocCpu;
  Totals.PhaseSeconds:= FPhaseCpu;
  Totals.CpuSeconds := CpuSecondsNow;
  Totals.AnyRule    := AAnyRule;
  Totals.Slots      := ASlots;
  Totals.AppendTicks:= AAppendTicks;
  Totals.Typed      := TypedCounts;
  Totals.TypedRan   := TypedRulesRan;
  Totals.SchemaSaid := SchemaReportSaid;
  FWriter.Finish(Totals);
end;

function LintWorkerOfThisProcess: ILintWorker;
begin
  Result:= nil;
  var Said: string:= GetEnvironmentVariable(SCAN_WORKER_ENV);
  if Said = '' then Exit;
  Winapi.Windows.SetEnvironmentVariable(SCAN_WORKER_ENV, nil); { not for a process this one starts }
  var Parts: TArray<string>:= Said.Split(['|']);
  if Length(Parts) <> 2 then raise EScanShard.CreateFmt('%s=%s: not what lint-all --jobs sets', [SCAN_WORKER_ENV, Said]);
  Result:= TLintWorker.Create(Parts[0], StrToInt(Parts[1]));
end;

{ ---- how many -------------------------------------------------------------------------------- }

{ Megabytes that new processes can use: free memory, or what the page file still backs when that is less. }
function FreeMemoryMB: Int64;
begin
  Result:= StrToInt64Def(GetEnvironmentVariable(TEST_FREE_ENV), -1);
  if Result >= 0 then Exit;
  var Status: TMemoryStatusEx:= Default(TMemoryStatusEx);
  Status.dwLength:= SizeOf(Status);
  if not GlobalMemoryStatusEx(Status) then Exit(0);
  Result:= Min(Int64(Status.ullAvailPhys), Int64(Status.ullAvailPageFile)) div BYTES_PER_MB;
end;

function LimitPerProcessMB: Int64;
begin
  Result:= StrToInt64Def(GetEnvironmentVariable(TEST_LIMIT_ENV), LIMIT_MB);
end;

function LintJobsRefusal(const AArgs: TArgs): string;
begin
  Result:= '';
  if AArgs.JobsText = '' then Exit;
  var Count: Integer;
  if not TryStrToInt(AArgs.JobsText, Count) or (Count < 1) or (Count > MAX_SCAN_PROCESSES) then
    Result:= Format('ERROR: lint-all: --jobs %s: a number from 1 to %d is expected. Nothing was answered.', [AArgs.JobsText, MAX_SCAN_PROCESSES]);
end;

{ The arguments of this process name lint-all: only then can another one be started for the same run. A program that runs the engine in its own
  process is no drag-lint.exe: started once more it would do its own work, and the report stayed empty. }
function RunIsLintAllItself(const AArgs: TArgs): Boolean;
begin
  if IsInProcessHost or not SameText(AArgs.Command, 'lint-all') then Exit(False);
  for var I: Integer:= 1 to ParamCount do
    if SameText(ParamStr(I), 'lint-all') then Exit(True);
  Result:= False;
end;

{ How many processes a run without --jobs may use, at least 1: AFiles files, AProcessors logical processors, AMost the
  highest number. The free memory is not looked at. }
function AutoLintJobs(AFiles, AProcessors, AMost: Integer): Integer;
begin
  Result:= Max(1, Min(AMost, Min(AFiles div AUTO_FILES, AProcessors - AProcessors div AUTO_FREE_PART)));
end;

function LintJobsFor(const AArgs: TArgs; AFiles: Integer; out ANote: string): Integer;
begin
  ANote := '';
  var Asked: Boolean:= AArgs.JobsText <> '';
  Result:= if Asked then Max(1, Min(AArgs.Jobs, AFiles))
    else AutoLintJobs(AFiles, TThread.ProcessorCount, Min(MAX_SCAN_PROCESSES, StrToIntDef(GetEnvironmentVariable(AUTO_ENV), AUTO_MAX)));
  if Result = 1 then Exit;
  if AArgs.Fix or not RunIsLintAllItself(AArgs) then
  begin
    if Asked then ANote:= Format('lint-all: note: --jobs %d: one process scans (%s)', [AArgs.Jobs,
      if AArgs.Fix then 'a run with --fix' else 'the run is part of another command']);
    Exit(1);
  end;
  var Free: Int64:= FreeMemoryMB;
  var Fit : Integer:= Max(1, Min(Int64(Result), (Free - RESERVE_MB) div PLAN_MB));
  if Asked and (Fit < Result) then
    ANote:= Format('WARNING: lint-all: --jobs %d: %d MB of memory are free, enough for %d scan process%s of %d MB (%d MB stay free)',
      [AArgs.Jobs, Free, Fit, IfThen(Fit = 1, '', 'es'), PLAN_MB, RESERVE_MB]);
  Result:= Fit;
end;

{ ---- the parent ------------------------------------------------------------------------------ }

{ The arguments of this run for a scan process. The RTL gives no argument with a quote in it, so quotes around each are enough. }
function WorkerArguments: string;
begin
  var Kept: TArray<string>:= nil;
  var I: Integer:= 1;
  while I <= ParamCount do
  begin
    var Arg: string:= ParamStr(I);
    if MatchText(Arg, PARENT_VALUES) then Inc(I)
    else if not MatchText(Arg, PARENT_FLAGS) then Kept:= Kept + ['"' + Arg + '"'];
    Inc(I);
  end;
  Result:= string.Join(' ', Kept + ['--no-reindex']);
end;

procedure AddSlots(var ASum: TArray<TShardSlot>; const AMore: TArray<TShardSlot>);
begin
  if Length(ASum) < Length(AMore) then SetLength(ASum, Length(AMore));
  for var I: Integer:= 0 to High(AMore) do
  begin
    Inc(ASum[I].Ticks, AMore[I].Ticks);
    Inc(ASum[I].Files, AMore[I].Files);
    ASum[I].Ran:= ASum[I].Ran or AMore[I].Ran;
  end;
end;

{ What a piece of work left behind beside its findings, as if it had been done now. ASaid = its lines on stderr. }
procedure TakeOverNotes(const AItem: TShardFile; const ASaid: TArray<string>);
begin
  for var Line: string in ASaid do Writeln(ErrOutput, Line);  // dl:ok writeln-in-source@7b40 -- REVIEWED 2026-12-26 LINTSPEED29-B: this is the output of the command line program itself, on stderr where the report does not go; there is no logger
  for var Skip: TRuleSkip in AItem.RuleSkips do AddRuleSkip(Skip);
  for var Source: TUnreadSource in AItem.Unread do TSourceFile.Report(Source.Path, Source.Reason);
  for var Site: TUndecidedSite in AItem.Withheld do NoteUndecidedSite(Site.FilePath, Site.Line, Site.Rule, Site.Project);
  for var Use: TOtherIndexUse in AItem.OtherIndexes do AddOtherIndexUse(Use);
end;

{ Takes over what the processes brought back; the lists of notes get it in the order of the files. }
function TakeOver(const AOutcome: TPoolOutcome; const AFindings: TList<TLintFinding>; const ALinter: TLinter; const ATimer: ILintPhaseTimer;
  const APasses: TArray<string>): TPooledScan;
begin
  Result:= Default(TPooledScan);
  Result.StoppedAt:= if AOutcome.Stopped then Length(AOutcome.Files) else -1;
  Result.DocsDone := AOutcome.DocsDone;
  Result.Docs     := AOutcome.Docs;
  Result.DocsSaid := AOutcome.DocsSaid;
  Result.Phases    := AOutcome.Phases;
  Result.PhasesSaid:= AOutcome.PhasesSaid;
  var DocSeconds: Double:= 0;
  var PhaseSeconds: Double:= 0;
  for var I: Integer:= 0 to High(AOutcome.Files) do
  begin
    var Item: TShardFile:= AOutcome.Files[I];
    AFindings.AddRange(Item.Findings);
    TakeOverNotes(Item, AOutcome.Said[I]);
    ALinter.AddHarvest(Item.ExcSites, Item.ExcCandidates);
  end;
  for var Totals: TShardTotals in AOutcome.Totals do
  begin
    AddSlots(Result.Slots, Totals.Slots);
    Inc(Result.AppendTicks, Totals.AppendTicks);
    Result.AnyRule:= Result.AnyRule or Totals.AnyRule;
    AddTypedCounts(Totals.Typed);
    if Totals.TypedRan then NoteTypedRulesRan;
    if Totals.SchemaSaid then NoteSchemaReportSaid;
    ATimer.AddProcessorTime(Totals.CpuSeconds);
    DocSeconds:= DocSeconds + Totals.DocSeconds;
    PhaseSeconds:= PhaseSeconds + Totals.PhaseSeconds;
  end;
  if Result.Phases <> nil then ATimer.AddFact('project-wide passes (' + string.Join(', ', APasses) + '), done in the scan processes, cpu s', 'scan_project_wide_cpu_seconds', Round(PhaseSeconds));
  if Result.DocsDone then ATimer.AddFact('doc-drift, done in the scan processes, cpu s', 'scan_doc_drift_cpu_seconds', Round(DocSeconds));
end;

function TakeOverPhase(const AScan: TPooledScan; const AName: string; out AFindings: TArray<TLintFinding>): Boolean;
begin
  AFindings:= nil;
  var At: Integer:= IndexText(AName, AScan.PhaseNames);
  Result:= (At >= 0) and not AScan.Phases[At].Undone; { all of them are there: a stopped run does not come here }
  if not Result then Exit;
  TakeOverNotes(AScan.Phases[At], AScan.PhasesSaid[At]);
  AFindings:= AScan.Phases[At].Findings;
end;

function TakeOverDocs(const AScan: TPooledScan): TArray<TLintFinding>;
begin
  var Found: TList<TLintFinding>:= TList<TLintFinding>.Create;
  try
    var Decls: Integer:= 0;
    var Files: TArray<string>:= nil;
    for var I: Integer:= 0 to High(AScan.Docs) do
    begin
      var Part: TShardFile:= AScan.Docs[I];
      Found.AddRange(Part.Findings);
      TakeOverNotes(Part, AScan.DocsSaid[I]);
      Inc(Decls, Part.StaleDecls);
      for var Name: string in Part.StaleFiles do
        if not MatchText(Name, Files) then Files:= Files + [Name];
    end;
    TDocLintRules.NoteNotGraded(Decls, Files);
    Result:= Found.ToArray;
  finally
    Found.Free;
  end;
end;

{ One file that ends a scan process, or one rule that never comes back, must not cost the report: the scan is done again without it. }
function ScanWithoutFatalFiles(const ASetup: TPoolSetup): TPoolOutcome;
begin
  Result:= Default(TPoolOutcome);
  var Setup: TPoolSetup:= ASetup;
  var Number: Integer:= 0;
  while Length(Setup.Plan.Fatal) < MAX_TRIES do
  begin
    Inc(Number);
    Setup.Folder:= TPath.Combine(ASetup.Folder, Number.ToString);
    CreateFolderIfMissing(Setup.Folder);
    Result:= RunScanPool(Setup);
    if Result.Standstill.Rules <> nil then
    begin
      if not LeaveOutAndSay(Result.Standstill) then Exit;
      Continue;
    end;
    if Result.Fatal.Path = '' then Exit;
    Setup.Plan.Fatal:= Setup.Plan.Fatal + [Result.Fatal];
  end;
end;
function ScanInProcesses(AJobs: Integer; const APlan: TScanPlan; const AFindings: TList<TLintFinding>;
  const ALinter: TLinter; const ATimer: ILintPhaseTimer; const AOnProgress: TProc<Integer, string>): TPooledScan;
begin
  Result:= Default(TPooledScan);
  var Setup: TPoolSetup:= Default(TPoolSetup);
  Setup.Jobs            := AJobs;
  Setup.Exe             := ParamStr(0);
  Setup.Arguments       := WorkerArguments;
  Setup.Plan            := APlan;
  Setup.Plan.Order      := LongestFirst(APlan.FilePaths);
  Setup.MemoryLimit     := (AJobs + Min(AJobs, Length(APlan.Phases))) * LimitPerProcessMB * BYTES_PER_MB; { a second share for each process that can be in a project-wide pass; it does one at a time }
  Setup.OnProgress      := AOnProgress;
  Setup.StopAsked       := function: Boolean begin Result:= BatchStandDownTaken; end;
  Setup.Folder          := TPath.Combine(TPath.GetTempPath, Format('%s%d_%s', [SCAN_DIR_PREFIX, GetCurrentProcessId, TGUID.NewGuid.ToString]));
  SweepDeadOwnerDirs(TPath.GetTempPath, SCAN_DIR_PREFIX);
  try
    CreateFolderIfMissing(Setup.Folder);
    try
      var Outcome: TPoolOutcome:= ScanWithoutFatalFiles(Setup);
      if Outcome.Error <> '' then
      begin
        Result.Error:= Outcome.Error;
        Exit;
      end;
      Result:= TakeOver(Outcome, AFindings, ALinter, ATimer, APlan.Phases);
      Result.PhaseNames:= APlan.Phases;
      ATimer.AddFact('scan processes', 'scan_processes', AJobs);
      var Peak: Int64;
      MemoryOfThisProcess(Peak);
      ATimer.AddFact('scan: peak memory of all processes together, MB', 'scan_peak_mb', (Outcome.PeakBytes + Peak) div BYTES_PER_MB);
      ATimer.AddFact('scan: limit for the scan processes together, MB', 'scan_limit_mb', Setup.MemoryLimit div BYTES_PER_MB);
    finally
      TDirectory.Delete(Setup.Folder, True);
    end;
  except
    on E: Exception do Result.Error:= Format('the scan processes could not be run: %s: %s', [E.ClassName, E.Message]);
  end;
end;

end.
