unit DRagLint.Sql.Deadline;

/// <summary>The hard end of the time cap of `drag-lint sql`.</summary>
/// <remarks>The progress handler of SQLite runs between the steps of a query and never inside one function call, and
/// some calls (LIKE and GLOB on a very long value among them) take minutes. SQLite has no way to stop them from
/// outside either: sqlite3_interrupt is read at the same places. So a thread watches the clock and ends the PROCESS
/// when the statement is still running after the cap. It is for the command-line verb only, whose connection is
/// read-only and whose answer is not yet written while the statement runs.</remarks>

interface

uses
  System.Classes,
  System.SysUtils,
  System.SyncObjs;

var
  /// <summary>True only in the one-shot command (set by drag-lint.dpr). In every other host the deadline does
  /// nothing: a host that serves more than one request must never be ended.</summary>
  GSqlDeadlineMayEndProcess: Boolean = False; // dl:ok mutable-global-variable@b303 -- set once by the program's main block before any thread starts, then only read

type
  /// <summary>Armed while one statement runs; freeing it disarms it.</summary>
  /// <remarks>Create and free on the thread that runs the statement.</remarks>
  TSqlDeadline = class
  private
    FDone : TEvent;
    FWatch: TThread;
  public
    /// <summary>Starts the clock.</summary>
    /// <param name="pAfterMs">Milliseconds until the process ends.</param>
    /// <param name="pMessage">The line written to stderr before it ends.</param>
    /// <param name="pExitCode">The exit code of the process.</param>
    /// <param name="pBeforeEnd">Writes the answer for stdout, on the thread of the clock, just before the process ends; nil = none.</param>
    constructor Create(pAfterMs: Cardinal; const pMessage: string; pExitCode: Integer; const pBeforeEnd: TProc);
    destructor Destroy; override;
  end;

implementation

uses
  Winapi.Windows;

constructor TSqlDeadline.Create(pAfterMs: Cardinal; const pMessage: string; pExitCode: Integer; const pBeforeEnd: TProc);
begin
  inherited Create;
  if not GSqlDeadlineMayEndProcess then Exit;
  FDone := TEvent.Create(nil, True, False, '');
  FWatch:= TThread.CreateAnonymousThread(
    procedure // dl:ok exception-escapes-thread@0487 -- the thread only waits, writes one line and ends the process; if the write raises, the statement runs on and SQLite's own cap still applies
    begin
      if FDone.WaitFor(pAfterMs) <> wrTimeout then Exit;
      Writeln(ErrOutput, pMessage);
      Flush(ErrOutput);
      try
        if Assigned(pBeforeEnd) then pBeforeEnd();
      finally
        { not ExitProcess: the other thread is inside SQLite and may hold its locks }
        TerminateProcess(GetCurrentProcess, Cardinal(pExitCode)); // dl:ok halt-in-library@c9ab -- the one way to end a statement SQLite cannot stop; only the read-only sql verb creates this object
      end;
    end);
  FWatch.FreeOnTerminate:= False;
  FWatch.Start;
end;

destructor TSqlDeadline.Destroy;
begin
  if FWatch <> nil then
  begin
    FDone.SetEvent;
    FWatch.WaitFor;
    FWatch.Free;
  end;
  FDone.Free;
  inherited;
end;

end.
