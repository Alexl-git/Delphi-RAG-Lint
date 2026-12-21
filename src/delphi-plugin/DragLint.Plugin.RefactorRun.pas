unit DragLint.Plugin.RefactorRun;

{ Runs one drag-lint refactor command line off the main thread, stall-bounded (IDE-HANG, 1.40; CliAsync since 1.42).
  Split out of RefactorForm in 2.1 so the shared dialog (RefactorDialog) and RefactorForm no longer use each other. }

interface

type
  /// <summary>Receives one refactor CLI run's result on the MAIN thread.</summary>
  /// <param name="AExitCode">The child's exit code; ProcRun's PROCRUN_TIMED_OUT_EXIT_CODE
  /// when it was killed for making no progress; -1 when it could not start.</param>
  /// <param name="AOutput">stdout and stderr, interleaved (a CLI refusal included).</param>
  TRefactorRunDone = reference to procedure(AExitCode: Integer; const AOutput: string);

const
  /// <summary>STALL budget of a refactor CLI run (ProcRun semantics): the child is
  /// killed only after this long with neither output nor CPU. A run that keeps
  /// working is never cut short -- its answer is always delivered.</summary>
  REFACTOR_STALL_MS = 60000;

  /// <summary>STALL budget of an APPLY run (Rename, Extract Method): the write goes through the compile gate, which
  /// builds the project before and after; a large project can sit idle for minutes on a link or a lock.</summary>
  REFACTOR_APPLY_STALL_MS = 300000;

/// <summary>Runs one drag-lint refactor command line on a worker thread and hands
/// the result to ADone on the main thread (IDE-HANG, 1.40; CliAsync since 1.42).</summary>
/// <param name="ACmdLine">Full command line, as CreateProcessW takes it.</param>
/// <param name="ADone">Called exactly once, on the main thread, however late.</param>
/// <param name="AStallMs">Stall budget; defaults to REFACTOR_STALL_MS.</param>
/// <remarks>Never waits: returns before the child is spawned. The dialogs keep
/// pumping messages meanwhile and refuse to close until ADone has run.</remarks>
procedure RunRefactorCliAsync(const ACmdLine: string; const ADone: TRefactorRunDone; AStallMs: Integer = REFACTOR_STALL_MS);

implementation

uses
  DragLint.Plugin.Telemetry, // dl:unit DragLint.Plugin.Telemetry accepted -- DLT logs a run that could not start
  DragLint.Plugin.CliAsync;

procedure RunRefactorCliAsync(const ACmdLine: string; const ADone: TRefactorRunDone; AStallMs: Integer);
begin
  RunCliAsync(ACmdLine,
    procedure(AExitCode: Integer; const AOutput: string)
    begin
      if AExitCode = -1 then DLT('refactor', 'refactor run failed: ' + AOutput);
      ADone(AExitCode, AOutput);
    end, AStallMs);
end;

end.