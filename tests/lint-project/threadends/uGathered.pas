unit uGathered;

{ Threads put into an array with "+": somebody waits for the array, or nobody does. uGathered.TRuns is a shortened copy of the runner of the
  settings program of this engine. }

interface

uses
  System.Classes;

type
  TRun = class(TThread)
  protected
    procedure Execute; override;
  end;

  TRuns = class
  private
    FRuns: TArray<TRun>;
    FLost: TArray<TRun>;
    FEach: TArray<TRun>;
  public
    destructor Destroy; override;
    procedure Go;
    procedure GoLost;
    procedure GoEach;
    procedure GoSum;
  end;

function Gathered: TArray<TRun>;

implementation

uses
  Winapi.Windows, System.SysUtils;

procedure TRun.Execute;
begin
end;

procedure TRuns.Go;
begin
  var Alive: TArray<TRun>:= nil;
  for var Old: TRun in FRuns do
    if Old.Finished then Old.Free else Alive:= Alive + [Old];
  var Run: TRun:= TRun.Create(True);
  FRuns:= Alive + [Run];
  Run.Start;
end;

procedure TRuns.GoLost;
begin
  var Run: TRun:= TRun.Create(True); // HIT
  FLost:= FLost + [Run];
  Run.Start;
end;

procedure TRuns.GoEach;
begin
  var Run: TRun:= TRun.Create(True);
  FEach:= FEach + [Run];
  Run.Start;
end;

{ a sum is no list: the handle is only counted }
procedure TRuns.GoSum;
begin
  var Total: Cardinal:= 0;
  var Handle: THandle:= BeginThread(nil, 0, nil, nil, 0, Total); // HIT
  Total:= Total + Handle;
end;

destructor TRuns.Destroy;
begin
  for var Run: TRun in FRuns do Run.Free;
  for var I: Integer:= 0 to High(FEach) do FEach[I].Free;
  Writeln(Length(FLost));
  inherited Destroy;
end;

function Gathered: TArray<TRun>;
begin
  var Run: TRun:= TRun.Create(False);
  Result:= Result + [Run];
end;

end.