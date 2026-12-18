unit DRagLint.Console.Runner;

/// <summary>One run of drag-lint.exe beside a live window: started on its own thread, read by polling, cancelled
/// as a process tree.</summary>
/// <remarks>The spawn itself (pipes, Job Object, tree kill) is the IDE plugin's DragLint.Plugin.ProcRun, which uses no
/// ToolsAPI: the console and the plugin run the engine through the same code.</remarks>

interface

uses
  System.Classes,
  System.SysUtils,
  System.SyncObjs,
  Winapi.Windows;

type
  /// <summary>One engine run. Create starts it; the owner polls Finished and Drain from a timer.</summary>
  /// <remarks>Nothing is queued to the main thread: the worker only appends to a locked buffer, so a chatty run
  /// cannot flood the message loop and a freed owner is never called back. One thread owns the object and calls its
  /// methods; freeing a run that still works cancels it first.</remarks>
  TDLEngineRun = class
  strict private
    FLock: TCriticalSection;
    FPending: TStringBuilder;
    FThread: TThread;
    FCancel: THandle;
    FStarted: UInt64;
    FElapsedMs: UInt64;
    FExitCode: Integer;
    FFinished: Boolean;
    procedure Append(pLine: string);
    procedure Work(const pExe, pCommandLine: string);
    function GetFinished: Boolean;
    function GetCancelled: Boolean;
    function GetElapsedMs: UInt64;
  public
    /// <summary>Starts the run and returns at once.</summary>
    /// <param name="pExe">Full path of the engine.</param>
    /// <param name="pArgs">The argument string, already quoted.</param>
    constructor Create(const pExe, pArgs: string);
    /// <summary>Cancels a run in progress, waits until its process tree is gone, then frees.</summary>
    destructor Destroy; override;
    /// <summary>Asks the run to end: the engine and every process it started are killed.</summary>
    /// <remarks>Returns at once; Finished turns True when the tree is gone. A no-op on a finished run.</remarks>
    procedure Cancel;
    /// <summary>Takes the output that arrived since the last call.</summary>
    /// <returns>Whole lines of stdout and stderr, interleaved, each ended by CRLF; '' when nothing is new.</returns>
    /// <remarks>Read Finished BEFORE the last Drain: the worker appends everything before it reports the end.</remarks>
    function Drain: string;
    /// <summary>True once the process has ended and all its output can be drained.</summary>
    property Finished: Boolean read GetFinished;
    /// <summary>The exit code; valid when Finished. Negative = it did not start or was cancelled.</summary>
    property ExitCode: Integer read FExitCode;
    /// <summary>True when the run ended because of Cancel; valid when Finished.</summary>
    property Cancelled: Boolean read GetCancelled;
    /// <summary>Wall time so far, or of the whole run once Finished, in milliseconds.</summary>
    property ElapsedMs: UInt64 read GetElapsedMs;
  end;

implementation

uses
  DragLint.Plugin.ProcRun;  // dl:ok uses-global-census@bcb6 -- REVIEWED 2026-12-18 CONSOLELINT: only the cancel exit code is shared; the other consts of ProcRun are not this unit's

const
  NO_STALL_LIMIT = 0;  // a rebuild may work in silence for hours; the user has Cancel
  NOT_STARTED = -1;

constructor TDLEngineRun.Create(const pExe, pArgs: string);
var
  CommandLine: string;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FPending := TStringBuilder.Create;
  FCancel := CreateEvent(nil, True, False, nil);
  if FCancel = 0 then
    RaiseLastOSError;
  FExitCode := NOT_STARTED;
  FStarted := GetTickCount64;
  CommandLine := '"' + pExe + '" ' + pArgs;
  FThread := TThread.CreateAnonymousThread(
    procedure  // dl:ok exception-escapes-thread@0487 -- REVIEWED 2026-12-16 CONSOLE-S1: the body is one call to Work, which catches everything and reports it as output
    begin
      Work(pExe, CommandLine);
    end);
  FThread.FreeOnTerminate := False;
  FThread.Start;
end;

destructor TDLEngineRun.Destroy;
begin
  if FThread <> nil then
  begin
    Cancel;
    FThread.WaitFor;
    FThread.Free;
  end;
  if FCancel <> 0 then
    CloseHandle(FCancel);
  FPending.Free;
  FLock.Free;
  inherited;
end;

procedure TDLEngineRun.Append(pLine: string);
begin
  FLock.Enter;
  try
    FPending.Append(pLine).Append(sLineBreak);
  finally
    FLock.Leave;
  end;
end;

procedure TDLEngineRun.Work(const pExe, pCommandLine: string);
var
  Code: Integer;
begin
  Code := NOT_STARTED;
  try
    if not RunCaptureStreaming(pCommandLine, Append, Code, NO_STALL_LIMIT, FCancel) and (Code = NOT_STARTED) then
      Append('could not start ' + pExe);
  except
    on E: Exception do
      Append(E.ClassName + ': ' + E.Message);
  end;
  FLock.Enter;
  try
    FExitCode := Code;
    FElapsedMs := GetTickCount64 - FStarted;
    FFinished := True;
  finally
    FLock.Leave;
  end;
end;

procedure TDLEngineRun.Cancel;
begin
  Win32Check(SetEvent(FCancel));
end;

function TDLEngineRun.Drain: string;
begin
  FLock.Enter;
  try
    Result := FPending.ToString;
    FPending.Clear;
  finally
    FLock.Leave;
  end;
end;

function TDLEngineRun.GetFinished: Boolean;
begin
  FLock.Enter;
  try
    Result := FFinished;
  finally
    FLock.Leave;
  end;
end;

function TDLEngineRun.GetCancelled: Boolean;
begin
  Result := Finished and (FExitCode = PROCRUN_CANCELLED_EXIT_CODE);
end;

function TDLEngineRun.GetElapsedMs: UInt64;
begin
  Result := if Finished then FElapsedMs else GetTickCount64 - FStarted;
end;

end.
