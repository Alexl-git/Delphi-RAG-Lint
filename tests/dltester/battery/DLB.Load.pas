unit DLB.Load;

/// <summary>How busy the machine is, as an AVERAGE over a window of time.</summary>
/// <remarks>A single reading said 90-96 % while the machine really ran at 47 %, and lanes were held back for an hour. So nothing here answers from
/// one reading: TDLBLoad keeps the CPU counters of the last window and divides the busy time by the whole time. Not thread-safe; the owner calls
/// Sample from its wait loop.</remarks>

interface

uses
  System.Generics.Collections;

type
  /// <summary>One reading of the CPU counters (100 ns units, all processors together).</summary>
  TDLBCpuSample = record
    /// <summary>When it was taken, in milliseconds.</summary>
    AtMs: Int64;
    /// <summary>Idle time so far.</summary>
    Idle: Int64;
    /// <summary>Idle, kernel and user time so far.</summary>
    Total: Int64;
  end;

  /// <summary>The average CPU load of the last window and of the whole run.</summary>
  TDLBLoad = class
  strict private
    FWindowMs: Int64;
    FFirst: TDLBCpuSample;
    FSamples: TQueue<TDLBCpuSample>;
    FLast: TDLBCpuSample;
  public
    /// <summary>Starts with one reading.</summary>
    /// <param name="pWindowMs">Length of the window in milliseconds.</param>
    constructor Create(pWindowMs: Int64);
    /// <summary>Frees the readings.</summary>
    destructor Destroy; override;
    /// <summary>Reads the counters now.</summary>
    procedure Sample;
    /// <summary>Adds a reading taken elsewhere (Sample calls it; a test feeds a known sequence).</summary>
    /// <param name="pSample">The reading; not older than the one before.</param>
    procedure Add(const pSample: TDLBCpuSample);
    /// <summary>The average of the last window.</summary>
    /// <returns>Percent, or -1 while the readings cover less than half the window.</returns>
    function WindowPercent: Double;
    /// <summary>The average since Create.</summary>
    /// <returns>Percent, or -1 before the second reading.</returns>
    function RunPercent: Double;
    /// <summary>Time covered since Create.</summary>
    /// <returns>Seconds between the first and the last reading.</returns>
    function RunSeconds: Double;
    /// <summary>WindowPercent as text for a report.</summary>
    /// <returns>e.g. 'cpu 47 % (average of the last 20 s)'.</returns>
    function Text: string;
    /// <summary>The average between two readings.</summary>
    /// <param name="pFrom">The earlier one.</param>
    /// <param name="pTo">The later one.</param>
    /// <returns>Percent, -1 when no time passed.</returns>
    class function Percent(const pFrom, pTo: TDLBCpuSample): Double; static;
  end;

const
  /// <summary>The window every report uses: 20 seconds.</summary>
  DLB_LOAD_WINDOW_MS = 20_000;

implementation

uses
  Winapi.Windows,
  System.SysUtils;

const
  UNKNOWN = -1;
  FULL_PERCENT = 100;
  MS_PER_SEC = 1000;
  HALF = 2;

function Ticks(const pTime: TFileTime): Int64;
begin
  Result:= Int64(pTime.dwHighDateTime) shl 32 or pTime.dwLowDateTime;
end;

constructor TDLBLoad.Create(pWindowMs: Int64);
begin
  inherited Create;
  FWindowMs:= pWindowMs;
  FSamples:= TQueue<TDLBCpuSample>.Create;
  Sample;
end;

destructor TDLBLoad.Destroy;
begin
  FSamples.Free;
  inherited;
end;

procedure TDLBLoad.Sample;
var
  Idle: TFileTime;
  Kernel: TFileTime;
  User: TFileTime;
  S: TDLBCpuSample;
begin
  if not GetSystemTimes(Idle, Kernel, User) then Exit;
  S.AtMs:= GetTickCount64;
  S.Idle:= Ticks(Idle);
  S.Total:= Ticks(Kernel) + Ticks(User); { the kernel time includes the idle time }
  Add(S);
end;

procedure TDLBLoad.Add(const pSample: TDLBCpuSample);
begin
  if FFirst.Total = 0 then FFirst:= pSample;
  FLast:= pSample;
  FSamples.Enqueue(pSample);
  while (FSamples.Count > 1) and (pSample.AtMs - FSamples.Peek.AtMs > FWindowMs) do FSamples.Dequeue;
end;

class function TDLBLoad.Percent(const pFrom, pTo: TDLBCpuSample): Double;
begin
  var Whole: Int64:= pTo.Total - pFrom.Total;
  if Whole <= 0 then Exit(UNKNOWN);
  Result:= FULL_PERCENT * (Whole - (pTo.Idle - pFrom.Idle)) / Whole;
end;

function TDLBLoad.WindowPercent: Double;  // dl:ok method-order@4e62 -- REVIEWED 2026-12-24 SELFLZ26: helper bodies stand before the first caller
begin
  if (FSamples.Count = 0) or (FLast.AtMs - FSamples.Peek.AtMs < FWindowMs div HALF) then Exit(UNKNOWN);
  Result:= Percent(FSamples.Peek, FLast);
end;

function TDLBLoad.RunPercent: Double;
begin
  Result:= Percent(FFirst, FLast);
end;

function TDLBLoad.RunSeconds: Double;
begin
  Result:= (FLast.AtMs - FFirst.AtMs) / MS_PER_SEC;
end;

function TDLBLoad.Text: string;
begin
  var P: Double:= WindowPercent;
  if P < 0 then Exit(Format('cpu not known yet (an average needs %d s)', [FWindowMs div HALF div MS_PER_SEC]));
  Result:= Format('cpu %.0f %% (average of the last %d s)', [P, FWindowMs div MS_PER_SEC]);
end;

end.
