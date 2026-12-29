unit DLT.Workers;

/// <summary>Runs the jobs of one test side by side, never more at a time than this run may start.</summary>
/// <remarks>A test that starts engines or compilers in threads of its own multiplies with the shards beside it. DLTESTER_WORKERS is the limit for one tester
/// process; DLBattery.exe sets it (`--workers`, else the cores divided by the shards), a tester started by hand has WORKERS_BY_HAND. A thread pool of the
/// RTL is no replacement: it always fills up to its minimum, a quarter of the cores, whatever its maximum says.</remarks>

interface

uses
  System.SysUtils;

const
  /// <summary>The environment variable with the limit.</summary>
  WORKERS_ENV = 'DLTESTER_WORKERS';
  /// <summary>How many processes one lint-all of the engine may start by itself; the driver gives it the same limit.</summary>
  LINT_JOBS_ENV = 'DRAGLINT_LINT_JOBS';
  /// <summary>The limit without the variable.</summary>
  WORKERS_BY_HAND = 4;

type
  /// <summary>A job failed.</summary>
  EDLWorker = class(Exception);

  /// <summary>The side-by-side runner of the tests.</summary>
  TDLWorkers = class
  public
    /// <summary>How many jobs may run at a time.</summary>
    /// <param name="pWanted">What the test would like.</param>
    /// <returns>pWanted or the limit of the run, whichever is smaller; at least 1.</returns>
    class function Allowed(pWanted: Integer): Integer; static;
    /// <summary>Runs pJob for 0 to pCount - 1 and returns when all have ended.</summary>
    /// <param name="pCount">Number of jobs; 0 does nothing.</param>
    /// <param name="pWanted">How many at a time the test would like.</param>
    /// <param name="pJob">One job; called in a thread that is not the main thread.</param>
    /// <exception cref="EDLWorker">A job raised: the message of the first one, after the others have ended. The jobs that had not started are left out.</exception>
    class procedure Run(pCount, pWanted: Integer; const pJob: TProc<Integer>); static;
  end;

implementation

uses
  System.Classes,
  System.Math,
  System.SyncObjs;

class function TDLWorkers.Allowed(pWanted: Integer): Integer;
begin
  var Limit: Integer:= StrToIntDef(GetEnvironmentVariable(WORKERS_ENV), WORKERS_BY_HAND);
  Result:= Max(1, Min(pWanted, Limit));
end;

class procedure TDLWorkers.Run(pCount, pWanted: Integer; const pJob: TProc<Integer>);
begin
  var Next: Integer:= -1;
  var Failed: Integer:= 0;
  var Said: string:= '';
  var Work: TProc:= procedure
    begin
      try
        var I: Integer:= TInterlocked.Increment(Next);
        while (I < pCount) and (TInterlocked.Add(Failed, 0) = 0) do
        begin
          pJob(I);
          I:= TInterlocked.Increment(Next);
        end;
      except // dl:ok try-except-swallowed@fbaf -- REVIEWED 2026-12-28 TESTS311: raised again in the thread of the test
        on E: Exception do
          if TInterlocked.Increment(Failed) = 1 then Said:= E.ClassName + ': ' + E.Message; // raised again below, in the thread of the test
      end;
    end;
  var Threads: TArray<TThread>:= nil;
  try
    for var N: Integer:= 1 to Min(pCount, Allowed(pWanted)) do
    begin
      var T: TThread:= TThread.CreateAnonymousThread(Work);
      T.FreeOnTerminate:= False;
      Threads:= Threads + [T];
      T.Start;
    end;
  finally
    for var T: TThread in Threads do
    begin
      T.WaitFor;
      T.Free;
    end;
  end;
  if Failed > 0 then raise EDLWorker.Create(Said);
end;

end.
