unit DRagLint.Lint.PhaseTimer;

/// <summary>2.9: where the time of a lint-all run went (--timings). Each phase has its elapsed time, the processor time of the
/// whole process in it, and whether it ran; a phase that no rule of the run needs is listed as skipped, with the reason.</summary>

interface

uses
  System.JSON;

type
  /// <summary>One phase of a run.</summary>
  TPhaseRow = record
    /// <summary>The phase as the progress lines name it, without a count in parentheses.</summary>
    Name: string;
    /// <summary>Elapsed seconds.</summary>
    Seconds: Double;
    /// <summary>Processor seconds of the process, all threads.</summary>
    CpuSeconds: Double;
    /// <summary>False when the phase was asked for its work and every answer was no.</summary>
    Ran: Boolean;
    /// <summary>Why it did not run; empty for the reason that holds for the whole run.</summary>
    Why: string;
  end;

  /// <summary>One per-file check, summed over all files of the run.</summary>
  TCheckRow = record
    /// <summary>The check.</summary>
    Name: string;
    /// <summary>Elapsed seconds.</summary>
    Seconds: Double;
    /// <summary>False when no rule of the run needs the check.</summary>
    Ran: Boolean;
  end;

  /// <summary>The clock of one lint-all run.</summary>
  /// <remarks>Not thread-safe; owned by the run. When it is off every call returns at once and no clock is read.</remarks>
  ILintPhaseTimer = interface
    ['{2F6D3C58-0D7C-4E0A-8F55-5C5C0E2A9D29}']
    /// <summary>Closes the open phase and opens the next one.</summary>
    /// <param name="AName">The phase; text from ' (' on is left out.</param>
    procedure Enter(const AName: string);
    /// <summary>Tells the timer whether the open phase does its work.</summary>
    /// <param name="AWanted">The answer of the gate in front of the work.</param>
    /// <param name="AWhy">The reason when AWanted is False and it is not the one of the whole run.</param>
    /// <returns>AWanted, so that the call can stand in the condition.</returns>
    /// <remarks>A phase that never asks counts as run; one that asks counts as run when one answer was yes.</remarks>
    function Due(AWanted: Boolean; const AWhy: string = ''): Boolean;
    /// <summary>Adds processor time that other processes spent on the open phase.</summary>
    /// <param name="ASeconds">Processor seconds.</param>
    procedure AddProcessorTime(ASeconds: Double);
    /// <summary>Adds a number to the end of the table and to the object.</summary>
    /// <param name="AText">What the table calls it.</param>
    /// <param name="AName">The member of the object.</param>
    /// <param name="AValue">The number.</param>
    procedure AddFact(const AText, AName: string; AValue: Int64);
    /// <summary>Adds the time of one per-file check.</summary>
    /// <param name="AName">The check.</param>
    /// <param name="ASeconds">Elapsed seconds over all files.</param>
    /// <param name="ARan">Whether a rule of the run needed it.</param>
    procedure AddCheck(const AName: string; ASeconds: Double; ARan: Boolean);
    /// <summary>The phases so far; the open one with its time up to now.</summary>
    /// <returns>In the order they were entered; nil when the timer is off.</returns>
    function Phases: TArray<TPhaseRow>;
    /// <summary>The table for the console.</summary>
    /// <returns>One line per row, with a header, the skipped rows and the total; nil when the timer is off.</returns>
    function Lines: TArray<string>;
    /// <summary>The same as an object: seconds, cpu_seconds, phases[] (phase, ran, seconds, cpu_seconds) and checks[] (check, ran, seconds);
    /// a row that did not run has skipped_because. The facts are members of their own.</summary>
    /// <returns>A new object the caller owns; nil when the timer is off.</returns>
    function ToJson: TJSONObject;
  end;

/// <summary>A timer for one run.</summary>
/// <param name="AActive">False gives a timer that measures nothing.</param>
/// <param name="ASkipReason">Why a phase is left out in this run, for the table: a narrowed run and a run with the rules
/// switched off say it differently.</param>
/// <returns>The timer.</returns>
function NewPhaseTimer(AActive: Boolean; const ASkipReason: string): ILintPhaseTimer;

/// <summary>The processor time of this process so far, all threads.</summary>
/// <returns>Seconds; 0 when Windows does not say.</returns>
function CpuSecondsNow: Double;

implementation

uses
  Winapi.Windows,
  System.Diagnostics,
  System.SysUtils;

const
  FILETIME_PER_SECOND = 10_000_000; { 100 ns units }
  MS_PER_SECOND       = 1000;

type
  TFact = record
    Text : string;
    Name : string;
    Value: Int64;
  end;

  TLintPhaseTimer = class(TInterfacedObject, ILintPhaseTimer)
  strict private
    FActive : Boolean;
    FReason : string;
    FRows   : TArray<TPhaseRow>;
    FChecks : TArray<TCheckRow>;
    FFacts  : TArray<TFact>;
    FOpen   : Boolean;
    FAsked  : Boolean; { the open phase has asked Due }
    FMark   : Int64;   { tick stamp at which the open phase began }
    FCpuMark: Double;
    procedure Charge(var ARow: TPhaseRow);
    procedure AddRow(ATo: TJSONArray; const AKind: string; const ARow: TPhaseRow);
  public
    constructor Create(AActive: Boolean; const ASkipReason: string);
    procedure Enter(const AName: string);
    function Due(AWanted: Boolean; const AWhy: string = ''): Boolean;
    procedure AddProcessorTime(ASeconds: Double);
    procedure AddFact(const AText, AName: string; AValue: Int64);
    procedure AddCheck(const AName: string; ASeconds: Double; ARan: Boolean);
    function Phases: TArray<TPhaseRow>;
    function Lines: TArray<string>;
    function ToJson: TJSONObject;
  end;

function CpuSecondsNow: Double;
var
  Created, Exited, Kernel, User: TFileTime;
begin
  if not GetProcessTimes(GetCurrentProcess, Created, Exited, Kernel, User) then Exit(0);
  Result:= (Int64(Kernel) + Int64(User)) / FILETIME_PER_SECOND;
end;

{ Milliseconds are all the clocks are good for. }
function Rounded(ASeconds: Double): Double;
begin
  Result:= Round(ASeconds * MS_PER_SECOND) / MS_PER_SECOND;
end;

constructor TLintPhaseTimer.Create(AActive: Boolean; const ASkipReason: string);
begin
  inherited Create;
  FActive:= AActive;
  FReason:= ASkipReason;
end;

procedure TLintPhaseTimer.Charge(var ARow: TPhaseRow);
begin
  ARow.Seconds   := (TStopwatch.GetTimeStamp - FMark) / TStopwatch.Frequency;
  ARow.CpuSeconds:= CpuSecondsNow - FCpuMark;
end;

procedure TLintPhaseTimer.Enter(const AName: string);
begin
  if not FActive then Exit;
  if FOpen then Charge(FRows[High(FRows)]);
  var Row: TPhaseRow:= Default(TPhaseRow);
  Row.Name:= AName;
  var Count: Integer:= AName.IndexOf(' (');
  if Count > 0 then Row.Name:= AName.Substring(0, Count);
  Row.Ran:= True;
  FRows   := FRows + [Row];
  FOpen   := True;
  FAsked  := False;
  FMark   := TStopwatch.GetTimeStamp;
  FCpuMark:= CpuSecondsNow;
end;

function TLintPhaseTimer.Due(AWanted: Boolean; const AWhy: string): Boolean;
begin
  Result:= AWanted;
  if not (FActive and FOpen) then Exit;
  FRows[High(FRows)].Ran:= AWanted or (FAsked and FRows[High(FRows)].Ran);
  FAsked:= True;
  FRows[High(FRows)].Why:= if AWanted then '' else AWhy;
end;

procedure TLintPhaseTimer.AddProcessorTime(ASeconds: Double);
begin
  FCpuMark:= FCpuMark - ASeconds;
end;

procedure TLintPhaseTimer.AddFact(const AText, AName: string; AValue: Int64);
begin
  if not FActive then Exit;
  var Fact: TFact;
  Fact.Text := AText;
  Fact.Name := AName;
  Fact.Value:= AValue;
  FFacts:= FFacts + [Fact];
end;

procedure TLintPhaseTimer.AddCheck(const AName: string; ASeconds: Double; ARan: Boolean);
begin
  if not FActive then Exit;
  var Row: TCheckRow;
  Row.Name   := AName;
  Row.Seconds:= ASeconds;
  Row.Ran    := ARan;
  FChecks:= FChecks + [Row];
end;

function TLintPhaseTimer.Phases: TArray<TPhaseRow>;
begin
  Result:= Copy(FRows);
  if FOpen then Charge(Result[High(Result)]);
end;

function TLintPhaseTimer.Lines: TArray<string>;
begin
  Result:= nil;
  if not FActive then Exit;
  Result:= [Format('%-52s %10s %10s', ['lint-all timings: phase', 'seconds', 'cpu s'])];
  var Sum: Double:= 0;
  var Cpu: Double:= 0;
  for var Row: TPhaseRow in Phases do
  begin
    Sum:= Sum + Row.Seconds;
    Cpu:= Cpu + Row.CpuSeconds;
    if Row.Ran then Result:= Result + [Format('  %-50s %10.2f %10.2f', [Row.Name, Row.Seconds, Row.CpuSeconds], TFormatSettings.Invariant)]
    else Result:= Result + [Format('  %-50s %10s   %s', [Row.Name, 'skipped', (if Row.Why <> '' then Row.Why else FReason)])];
  end;
  Result:= Result + [Format('  %-50s %10.2f %10.2f', ['total', Sum, Cpu], TFormatSettings.Invariant)];
  for var Fact: TFact in FFacts do Result:= Result + [Format('  %-50s %10d', [Fact.Text, Fact.Value])];
  if Length(FChecks) = 0 then Exit;
  Result:= Result + ['  checks of the per-file scan, all files together'];
  for var Row: TCheckRow in FChecks do
    if Row.Ran then Result:= Result + [Format('    %-48s %10.2f', [Row.Name, Row.Seconds], TFormatSettings.Invariant)]
    else Result:= Result + [Format('    %-48s %10s   %s', [Row.Name, 'skipped', FReason])];
end;

{ A check has no processor time of its own: CpuSeconds is negative then. }
procedure TLintPhaseTimer.AddRow(ATo: TJSONArray; const AKind: string; const ARow: TPhaseRow);
begin
  var Row: TJSONObject:= TJSONObject.Create;
  Row.AddPair(AKind, ARow.Name);
  Row.AddPair('ran', TJSONBool.Create(ARow.Ran));
  Row.AddPair('seconds', TJSONNumber.Create(Rounded(ARow.Seconds)));
  if ARow.CpuSeconds >= 0 then Row.AddPair('cpu_seconds', TJSONNumber.Create(Rounded(ARow.CpuSeconds)));
  if not ARow.Ran then Row.AddPair('skipped_because', if ARow.Why <> '' then ARow.Why else FReason);
  ATo.AddElement(Row);
end;

function TLintPhaseTimer.ToJson: TJSONObject;
begin
  Result:= nil;
  if not FActive then Exit;
  Result:= TJSONObject.Create;
  var PhaseArr: TJSONArray:= TJSONArray.Create;
  var CheckArr: TJSONArray:= TJSONArray.Create;
  var Sum: Double:= 0;
  var Cpu: Double:= 0;
  for var Row: TPhaseRow in Phases do
  begin
    Sum:= Sum + Row.Seconds;
    Cpu:= Cpu + Row.CpuSeconds;
    AddRow(PhaseArr, 'phase', Row);
  end;
  for var Check: TCheckRow in FChecks do
  begin
    var Row: TPhaseRow:= Default(TPhaseRow);
    Row.Name      := Check.Name;
    Row.Seconds   := Check.Seconds;
    Row.CpuSeconds:= -1;
    Row.Ran       := Check.Ran;
    AddRow(CheckArr, 'check', Row);
  end;
  Result.AddPair('seconds', TJSONNumber.Create(Rounded(Sum)));
  Result.AddPair('cpu_seconds', TJSONNumber.Create(Rounded(Cpu)));
  for var Fact: TFact in FFacts do Result.AddPair(Fact.Name, TJSONNumber.Create(Fact.Value));
  Result.AddPair('phases', PhaseArr);
  Result.AddPair('checks', CheckArr);
end;

function NewPhaseTimer(AActive: Boolean; const ASkipReason: string): ILintPhaseTimer;
begin
  Result:= TLintPhaseTimer.Create(AActive, ASkipReason);
end;

end.