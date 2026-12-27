unit DRagLint.V270.DeadlockItems;

{ 2.9 -- one deadlock of the report `flow --deadlocks`, as DRagLint.V270.MainDeadlock and DRagLint.V270.LockOrders find it.
  Proved means: both sides are shown, each with the way from the start of its thread, and both name the same lock. What is
  not proved says what is missing. }

interface

uses
  DRagLint.V270.CallPaths
  ;

const
  /// <summary>Between two routines of a way.</summary>
  WAY_SEP = ' > ';

type
  /// <summary>What keeps the two sides waiting.</summary>
  /// <remarks>dkMainLock: the main thread waits for a lock, its holder needs the main thread. dkMainEnd: the main thread waits
  /// for the end of a thread that needs it. dkWorkerWait: a worker holds that lock and waits for a second thread that needs the
  /// main thread. dkLockOrder: two locks, taken in opposite order. dkCallback: an event or callback runs while a lock is held.</remarks>
  TDeadlockKind = (dkMainLock, dkMainEnd, dkWorkerWait, dkLockOrder, dkCallback);

  /// <summary>How much is known.</summary>
  /// <remarks>dcProved: both sides. dcPossible: one part is missing, Reason names it. dcChecked: a callback under a lock whose
  /// known handlers take no lock in the opposite order.</remarks>
  TDeadlockCertainty = (dcProved, dcPossible, dcChecked);

  /// <summary>A line of a source.</summary>
  TCodePlace = record
    Path: string;
    Line: Integer;
    /// <summary>`uMain.pas:12`; '' for no place.</summary>
    /// <returns>The file name without its folder, and the line.</returns>
    function Shown: string;
    /// <summary>The place of one call.</summary>
    /// <param name="ARoutine">The routine.</param>
    /// <param name="ANode">The call in it.</param>
    /// <returns>Its file and line.</returns>
    class function OfCall(ARoutine: TPathRoutine; const ANode: TPathNode): TCodePlace; static;
    /// <summary>A place from its parts.</summary>
    /// <param name="APath">The file.</param>
    /// <param name="ALine">The line.</param>
    /// <returns>The place.</returns>
    class function Make(const APath: string; ALine: Integer): TCodePlace; static;
  end;

  /// <summary>One thread of a deadlock.</summary>
  TDeadlockSide = record
    /// <summary>'main', 'worker', or '' when no start of a thread was found.</summary>
    Thread: string;
    /// <summary>The routines from the start of the thread to the wait, with WAY_SEP between them.</summary>
    Way: string;
    /// <summary>What it holds; '' for nothing.</summary>
    Holds: string;
    HeldAt: TCodePlace;
    /// <summary>What it waits for.</summary>
    WaitsFor: string;
    WaitAt: TCodePlace;
  end;

  /// <summary>One entry of the report.</summary>
  TDeadlockItem = record
    Kind: TDeadlockKind;
    Certainty: TDeadlockCertainty;
    /// <summary>The lock, the two locks, or the thread it is about.</summary>
    About: string;
    /// <summary>Why both sides mean the same lock, or what is missing.</summary>
    Reason: string;
    Sides: TArray<TDeadlockSide>;
    /// <summary>Further lines: the handlers of a callback.</summary>
    Notes: TArray<string>;
    /// <summary>Whether a side stands in a file of which the index does not know the uses of variables (TCallPaths.IsLight):
    /// a release or a third lock can be missing there, so the item is no proof.</summary>
    /// <param name="APaths">The calls of the project.</param>
    /// <returns>False for every item of a full index.</returns>
    function IsLight(APaths: TCallPaths): Boolean;
  end;

const
  THREAD_MAIN = 'main';
  THREAD_WORKER = 'worker';
  DEADLOCK_KIND_NAMES: array[TDeadlockKind] of string = ('main-thread-lock', 'main-thread-wait', 'worker-wait', 'lock-order', 'callback-under-lock');
  DEADLOCK_CERTAINTY_NAMES: array[TDeadlockCertainty] of string = ('proved', 'possible', 'checked');

implementation

uses
  System.SysUtils
  ;

function TCodePlace.Shown: string;
begin
  Result:= if Path = '' then '' else Format('%s:%d', [ExtractFileName(Path), Line]);
end;

function TDeadlockItem.IsLight(APaths: TCallPaths): Boolean;
begin
  Result:= False;
  for var LSide: TDeadlockSide in Sides do
    for var LPath: string in [LSide.HeldAt.Path, LSide.WaitAt.Path] do Result:= Result or (LPath <> '') and APaths.IsLight(LPath);
  Result:= Result and APaths.HasLightFiles;
end;

class function TCodePlace.Make(const APath: string; ALine: Integer): TCodePlace;
begin
  Result.Path:= APath;
  Result.Line:= ALine;
end;

class function TCodePlace.OfCall(ARoutine: TPathRoutine; const ANode: TPathNode): TCodePlace;
begin
  Result:= Make(ARoutine.Path, ARoutine.Calls[ANode.Call].Line);
end;

end.