unit DRagLint.CLI.FixWrite;

{ 2.10 TAILS300C: what a `lint --fix --apply` pass left in the files. The summary line and the --json rows are written from this
  record after the write, so neither can call a fix applied that the compile gate refused or took back. }

interface

uses
  DRagLint.Refactor.CompileGate;

type
  /// <summary>The state of one fix after the pass: in the file, never written, written and restored, or written while the restore failed.</summary>
  TFixWriteState = (fwsApplied, fwsRefused, fwsTakenBack, fwsRestoreFailed);

  /// <summary>A number of fixes for each state.</summary>
  TFixWriteCounts = array[TFixWriteState] of Integer;

  /// <summary>The outcome of the write of one fix pass.</summary>
  /// <remarks>Default(TFixWrite) = everything was written. Not thread-safe.</remarks>
  TFixWrite = record
    /// <summary>State of every file that is not in LeftOut.</summary>
    State: TFixWriteState;
    /// <summary>Full paths of the files the retry of the compile gate left out: written once, then restored.</summary>
    LeftOut: TArray<string>;
    /// <summary>Takes over what one run of the compile gate did.</summary>
    /// <param name="pGate">The outcome of the gate; a second call describes the retry.</param>
    /// <remarks>A retry refused before it wrote anything keeps the state "taken back" of the first run.</remarks>
    procedure Take(const pGate: TGateOutcome);
    /// <summary>What became of the fixes of one file.</summary>
    /// <param name="pFile">The file of the finding.</param>
    /// <returns>fwsTakenBack for a file of LeftOut, else State.</returns>
    function StateOf(const pFile: string): TFixWriteState;
  end;

const
  /// <summary>The values of `write_state` in a row of `lint --fix --apply --json`.</summary>
  FIX_WRITE_IDS: array[TFixWriteState] of string = ('applied', 'refused', 'taken-back', 'restore-failed');

/// <summary>The words of the summary line for some fixes of a pass, e.g. `applied` or `1 applied, 2 left for the next --fix run`.</summary>
/// <param name="pCounts">The fixes by state.</param>
/// <param name="pWaiting">Fixes this pass left for the next one.</param>
/// <param name="pWrite">The outcome of the write; it names the state when no fix was counted.</param>
/// <returns>One state alone without a number, several with their numbers.</returns>
function FixWriteText(const pCounts: TFixWriteCounts; pWaiting: Integer; const pWrite: TFixWrite): string;

implementation

uses
  System.SysUtils,
  System.StrUtils;

const
  STATE_TEXTS: array[TFixWriteState] of string = ('applied', 'refused, not written', 'taken back, the file is as before',
    'written, and taking it back FAILED: recovery.txt names the backups');

procedure TFixWrite.Take(const pGate: TGateOutcome);
begin
  if pGate.Applied then State:= fwsApplied
  else if pGate.RollbackFailed then State:= fwsRestoreFailed
  else if pGate.RolledBack then State:= fwsTakenBack
  else if State <> fwsTakenBack then State:= fwsRefused;
end;

function TFixWrite.StateOf(const pFile: string): TFixWriteState;
begin
  Result:= if MatchText(ExpandFileName(pFile), LeftOut) then fwsTakenBack else State;
end;

function FixWriteText(const pCounts: TFixWriteCounts; pWaiting: Integer; const pWrite: TFixWrite): string;
begin
  var Parts: TArray<string>:= nil;
  for var S: TFixWriteState:= Low(TFixWriteState) to High(TFixWriteState) do
    if (pCounts[S] > 0) or ((S = fwsApplied) and (pWaiting > 0) and (pWrite.State = fwsApplied)) then
      Parts:= Parts + [Format('%d %s', [pCounts[S], STATE_TEXTS[S]])];
  if (Length(Parts) <= 1) and (pWaiting = 0) then
  begin
    for var S: TFixWriteState:= Low(TFixWriteState) to High(TFixWriteState) do
      if pCounts[S] > 0 then Exit(STATE_TEXTS[S]);
    Exit(STATE_TEXTS[pWrite.State]);
  end;
  if pWaiting > 0 then Parts:= Parts + [Format('%d left for the next --fix run', [pWaiting])];
  Result:= string.Join(', ', Parts);
end;

end.