unit DLT.UnderLoad;

/// <summary>Repeats a check that measures wall-clock time when, and only when, the machine was full while it was red.</summary>
/// <remarks>A limit in seconds is a statement about a free machine. On a full one the red says nothing, so it is measured again with the SAME limit, at most
/// LOAD_ATTEMPTS times, and each repeat is named in the report ("DLT.Note: REPEATED"). On a free machine the first red counts; a lasting fault stays red
/// everywhere. For time limits only: a check that waits for an event has to wait for the event. The set-up of the check runs again too, so it must be
/// repeatable. Main thread only.</remarks>

interface

uses
  System.SysUtils;

const
  /// <summary>How often a red check is measured on a full machine.</summary>
  LOAD_ATTEMPTS = 5;
  /// <summary>From this share of processor time on the machine is full.</summary>
  LOAD_FULL_PERCENT = 85;
  /// <summary>First words of the line a repeat writes to stderr; DLB.Tester shows these lines.</summary>
  LOAD_NOTE = 'DLT.Note: REPEATED ';

type
  /// <summary>Processor time of the whole machine between two moments.</summary>
  TDLCpuSpan = record
  strict private
    FIdle, FAll: UInt64;
    class procedure Read(out pIdle, pAll: UInt64); static;
  public
    /// <summary>The span begins now.</summary>
    /// <returns>The span.</returns>
    class function Start: TDLCpuSpan; static;
    /// <summary>Share of the time since Start in which the processors worked.</summary>
    /// <returns>0 to 100.</returns>
    function Percent: Double;
  end;

  /// <summary>The repeater.</summary>
  TDLUnderLoad = class
  public
    /// <summary>Runs a check until it is green, or red on a machine that was not full, or LOAD_ATTEMPTS times.</summary>
    /// <param name="pName">Name of the check, for the note.</param>
    /// <param name="pRun">Runs it once and returns what is red, '' = green.</param>
    /// <returns>The answer of the last run.</returns>
    class function Measure(const pName: string; const pRun: TFunc<string>): string; static;
    /// <summary>Waits until something is true. The limit holds on a free machine; while the processors are full it begins again, LOAD_ATTEMPTS times in all.</summary>
    /// <param name="pName">What is waited for, for the note.</param>
    /// <param name="pCondition">Asked every pStepMs milliseconds, once at least.</param>
    /// <param name="pLimitMs">The limit on a free machine.</param>
    /// <param name="pStepMs">Pause between two looks.</param>
    /// <returns>True as soon as pCondition is true; False when the limit is over.</returns>
    /// <remarks>Not for a wait that has to end with False: that one takes LOAD_ATTEMPTS times as long on a full machine. From any thread.</remarks>
    class function WaitUntil(const pName: string; const pCondition: TFunc<Boolean>; pLimitMs, pStepMs: Cardinal): Boolean; static;
    /// <summary>The rule of Measure with a given load, for its own tests.</summary>
    /// <param name="pName">Name of the check.</param>
    /// <param name="pRun">Runs it once and returns what is red, '' = green.</param>
    /// <param name="pLoad">Returns the load of the run that has just ended, in percent.</param>
    /// <param name="pNote">Gets the line of each repeat.</param>
    /// <returns>The answer of the last run.</returns>
    class function MeasureAt(const pName: string; const pRun: TFunc<string>; const pLoad: TFunc<Double>; const pNote: TProc<string>): string; static;
  end;

/// <summary>Holds a step open longer and longer until an observer beside it has seen enough of it.</summary>
/// <param name="pFirst">The size of the first run: the milliseconds a test seam of the engine holds the step, or the number of rows where the step has no seam.</param>
/// <param name="pRun">Runs the step with the given hold and answers whether enough was seen WHILE it was held.</param>
/// <returns>False when LOAD_ATTEMPTS runs, each twice as long as the one before, were not enough.</returns>
/// <remarks>For a test that needs a number of looks at a running engine: on a full machine one look takes seconds, and a fixed hold is over before them.</remarks>
function HoldUntilSeen(pFirst: Integer; const pRun: TFunc<Integer, Boolean>): Boolean;

implementation

uses
  Winapi.Windows;

const
  WHOLE = 100;
  LOW_BITS = 32;
  SHOWN = 200;

function HoldUntilSeen(pFirst: Integer; const pRun: TFunc<Integer, Boolean>): Boolean;
begin
  Result:= False;
  for var I: Integer:= 0 to LOAD_ATTEMPTS - 1 do
  begin
    Result:= pRun(pFirst shl I);
    if Result then Exit;
    System.Writeln(ErrOutput, Format('%sa step of size %d was not seen often enough, now it is made twice as long', [LOAD_NOTE, pFirst shl I]));
  end;
end;

function Ticks(const pTime: TFileTime): UInt64;
begin
  Result:= UInt64(pTime.dwHighDateTime) shl LOW_BITS or pTime.dwLowDateTime;
end;

class procedure TDLCpuSpan.Read(out pIdle, pAll: UInt64);
var
  Idle, Kernel, User: TFileTime;
begin
  Win32Check(GetSystemTimes(Idle, Kernel, User));
  pIdle:= Ticks(Idle);
  pAll:= Ticks(Kernel) + Ticks(User); { the kernel time holds the idle time }
end;

class function TDLCpuSpan.Start: TDLCpuSpan;
begin
  Read(Result.FIdle, Result.FAll);
end;

function TDLCpuSpan.Percent: Double;
var
  Idle, All: UInt64;
begin
  Read(Idle, All);
  Result:= if All = FAll then 0 else WHOLE * (1 - (Idle - FIdle) / (All - FAll));
end;

class function TDLUnderLoad.MeasureAt(const pName: string; const pRun: TFunc<string>; const pLoad: TFunc<Double>; const pNote: TProc<string>): string;
begin
  Result:= '';
  for var I: Integer:= 1 to LOAD_ATTEMPTS do
  begin
    Result:= pRun();
    if Result = '' then Exit;
    var Load: Double:= pLoad();
    if (Load < LOAD_FULL_PERCENT) or (I = LOAD_ATTEMPTS) then Exit;
    pNote(Format('%s%s: red in run %d at %.0f %% processor load, measured again with the same limit: %s', [LOAD_NOTE, pName, I, Load,
      Result.Replace(#13, ' ').Replace(#10, ' ').Substring(0, SHOWN)]));
  end;
end;

class function TDLUnderLoad.Measure(const pName: string; const pRun: TFunc<string>): string;
begin
  var Span: TDLCpuSpan;
  Result:= MeasureAt(pName,
    function: string
    begin
      Span:= TDLCpuSpan.Start;
      Result:= pRun();
    end,
    function: Double
    begin
      Result:= Span.Percent;
    end,
    procedure(pLine: string)
    begin
      System.Writeln(ErrOutput, pLine);
    end);
end;

class function TDLUnderLoad.WaitUntil(const pName: string; const pCondition: TFunc<Boolean>; pLimitMs, pStepMs: Cardinal): Boolean;
begin
  Result:= Measure(pName,
    function: string
    begin
      var Last: UInt64:= GetTickCount64 + pLimitMs;
      repeat
        if pCondition() then Exit('');
        Sleep(pStepMs);
      until GetTickCount64 > Last;
      Result:= Format('not within %d ms', [pLimitMs]);
    end) = '';
end;

end.
