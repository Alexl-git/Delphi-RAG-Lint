unit DRagLint.CLI.StartWatch;

/// <summary>Watches the start of an index run, from the first check up to the open database, and never lets
/// a wait there be silent or endless.</summary>
/// <remarks>Written after one run that stood for 20 minutes with every thread waiting: its lock file existed, its
/// database did not, and nothing was printed. The stage heartbeat begins after that point.</remarks>

interface

/// <summary>Starts the watch, or names the next step when it runs already.</summary>
/// <param name="ACommand">The verb, the first word of each line.</param>
/// <param name="AStep">What the run does now, in words: 'reading the manifest'.</param>
/// <remarks>Call from the main thread. While the main thread uses no processor time for START_NOTE_MS a line on
/// stderr says which step it waits in; after START_LIMIT_MS the process ends with EXIT_START_STALLED. A start
/// that works, however slowly, is never ended. Nothing happens in an in-process host.</remarks>
procedure StartWatchStep(const ACommand, AStep: string);

/// <summary>Loads sqlite3.dll from the folder of the engine now instead of at the first connect of the process.</summary>
/// <remarks>For a process that is about to start its first thread. Loading a library and starting a thread both take
/// the lock of the Windows loader; one index start stood still for ever at exactly this load, in the second its status
/// thread started (seen once, with a test engine that carries EurekaLog). A missing file is no error here: the first
/// connect reports it.</remarks>
procedure LoadSqliteEarly;

/// <summary>Ends the watch: the database is open. Safe to call when none runs.</summary>
procedure StartWatchEnd;

const
  /// <summary>Exit code of a start that stood still for the limit; the number index --stall-exit-min uses.</summary>
  EXIT_START_STALLED = 8;

implementation

uses
  Winapi.Windows
  , System.Classes
  , System.SyncObjs
  , System.SysUtils
  , DRagLint.Core.ControlChannel { IsInProcessHost }
  ;

const
  START_NOTE_MS     = 20 * 1000;      { no processor time for this long: one line }
  START_LIMIT_MS    = 10 * 60 * 1000; { and for this long: the run ends }
  START_NOTE_ENV    = 'DRAGLINT_TEST_START_NOTE_MS';  { test seam }
  START_LIMIT_ENV   = 'DRAGLINT_TEST_START_LIMIT_MS'; { test seam }
  START_HANG_ENV    = 'DRAGLINT_TEST_START_HANG';     { test seam: the step that holds the text waits for ever }
  TICK_MS           = 250;
  MOVED_100NS       = 500 * 1000; { 50 ms of processor time of the main thread count as work }
  READY_WAIT_MS     = 5000; { how long the main thread gives the watch to be running }
  MSEC_PER_SEC      = 1000;

type
  TStartWatch = class(TThread)
  private
    FCommand: string          ;
    FStep   : string          ; { under FLock }
    FLock   : TCriticalSection;
    FStop   : TEvent          ;
    FReady  : TEvent          ;
    FMain   : THandle         ;
    FMute   : Boolean         ; { a write to stderr failed: no more lines }
    function MainWork: Int64;
    function StepText: string;
    procedure Tell(const AText: string);
    procedure Watch;
  protected
    procedure Execute; override;
  public
    constructor Create(const ACommand, AStep: string);
    destructor Destroy; override;
  end;

var
  GWatch: TStartWatch;

constructor TStartWatch.Create(const ACommand, AStep: string);
begin
  FCommand:= ACommand;
  FStep   := AStep;
  FLock   := TCriticalSection.Create;
  FStop   := TEvent.Create(nil, True, False, '');
  FReady  := TEvent.Create(nil, True, False, '');
  { a real handle: GetCurrentThread alone would mean the watch itself inside Execute }
  if not DuplicateHandle(GetCurrentProcess, GetCurrentThread, GetCurrentProcess, @FMain, 0, False, DUPLICATE_SAME_ACCESS) then FMain:= 0;
  inherited Create(False);
end;

destructor TStartWatch.Destroy;
begin
  FStop.SetEvent;
  inherited; { waits for the thread }
  if FMain <> 0 then CloseHandle(FMain);
  FReady.Free;
  FStop.Free;
  FLock.Free;
end;

function TStartWatch.StepText: string;
begin
  FLock.Enter;
  try
    Result:= FStep;
  finally
    FLock.Leave;
  end;
end;

{ Processor time of the main thread only: the status listener answers its clients while the start stands still. }
function TStartWatch.MainWork: Int64;
var
  Born, Ended, Kernel, User: TFileTime;
begin
  if not GetThreadTimes(FMain, Born, Ended, Kernel, User) then Exit(0);
  Result:= Int64(Kernel) + Int64(User);
end;

{ A closed stderr must not end the watch: the limit holds without the line too. }
procedure TStartWatch.Tell(const AText: string);
begin
  if FMute then Exit;
  try
    Writeln(ErrOutput, AText);
    Flush(ErrOutput);
  except // dl:ok try-except-swallowed@a280 -- REVIEWED 2026-12-26 W3-6: stderr is the only place this unit could report to, and it is what failed; the limit still ends the run
    on E: EInOutError do FMute:= True; { nobody reads stderr }
  end;
end;

procedure TStartWatch.Execute;
begin
  try
    Watch;
  except
    on E: Exception do Tell('NOTE: ' + FCommand + ': the start is not watched any more: ' + E.ClassName + ': ' + E.Message);
  end;
end;

procedure TStartWatch.Watch;
var
  NoteMs, LimitMs: Int64 ;
  Work, Seen     : Int64 ;
  MovedAt, NextAt: UInt64;
  Step, Last     : string;
begin
  NoteMs := StrToInt64Def(GetEnvironmentVariable(START_NOTE_ENV), START_NOTE_MS);
  LimitMs:= StrToInt64Def(GetEnvironmentVariable(START_LIMIT_ENV), START_LIMIT_MS);
  Seen   := MainWork;
  MovedAt:= GetTickCount64;
  NextAt := MovedAt + UInt64(NoteMs);
  Last   := StepText;
  FReady.SetEvent;
  while not Terminated and (FStop.WaitFor(TICK_MS) = wrTimeout) do
  begin
    var Now64: UInt64:= GetTickCount64;
    Work:= MainWork;
    Step:= StepText;
    if (Work - Seen >= MOVED_100NS) or (Step <> Last) then
    begin
      Seen   := Work;
      Last   := Step;
      MovedAt:= Now64;
      NextAt := Now64 + UInt64(NoteMs);
      Continue;
    end;
    if Now64 - MovedAt >= UInt64(LimitMs) then
    begin
      Tell(Format('ERROR: %s: nothing moved for %d s while %s; the run ends with exit code %d. No database was changed. Start it again.',
        [FCommand, (Now64 - MovedAt) div MSEC_PER_SEC, Step, EXIT_START_STALLED]));
      { TerminateProcess, not ExitProcess: the thread that stands still may hold the lock of the Windows loader, and
        ExitProcess would wait for it. The lock file of the index is deleted by Windows with its handle. }
      TerminateProcess(GetCurrentProcess, EXIT_START_STALLED); // dl:ok halt-in-library@6c90 -- REVIEWED 2026-12-26 W3-6: ending a start that stands still is what this unit is for; the CLI owns the process, an in-process host never starts the watch
    end;
    if Now64 >= NextAt then
    begin
      NextAt:= Now64 + UInt64(NoteMs);
      Tell(Format('NOTE: %s: waiting for %d s while %s (the run ends after %d s without progress).',
        [FCommand, (Now64 - MovedAt) div MSEC_PER_SEC, Step, LimitMs div MSEC_PER_SEC]));
    end;
  end;
end;

procedure StartWatchStep(const ACommand, AStep: string);
begin
  if IsInProcessHost then Exit;
  if GWatch = nil then
  begin
    GWatch:= TStartWatch.Create(ACommand, AStep);
    GWatch.FReady.WaitFor(READY_WAIT_MS); { so no library is loaded while this thread is being started }
  end
  else
  begin
    GWatch.FLock.Enter;
    try
      GWatch.FStep:= AStep;
    finally
      GWatch.FLock.Leave;
    end;
  end;
  var Hang: string:= GetEnvironmentVariable(START_HANG_ENV);
  if (Hang <> '') and AStep.Contains(Hang) then Winapi.Windows.Sleep(INFINITE);
end;

procedure LoadSqliteEarly;
begin
  LoadLibrary(PChar(ExtractFilePath(ParamStr(0)) + 'sqlite3.dll')); { stays loaded: every database verb needs it to its end }
end;

procedure StartWatchEnd;
begin
  FreeAndNil(GWatch);
end;

initialization

finalization
  StartWatchEnd;

end.