unit uTasks;

{ Tasks of the thread pool. }

interface

uses
  System.Threading;

type
  TLoader = class
  private
    FLoad: ITask;
    FCancelled: ITask;
  public
    procedure Start;
    procedure Stop;
  end;

procedure Loose;
procedure Waited;
procedure WaitedTogether;

implementation

procedure Work;
begin
end;

procedure Loose;
begin
  TTask.Run(Work); // HIT
  TTask.Create(Work).Start; // HIT
end;

procedure Waited;
var
  Load: ITask;
  Number: IFuture<Integer>;
begin
  Load:= TTask.Run(Work);
  Load.Wait;
  Number:= TTask.Future<Integer>(function: Integer begin Result:= 1; end);
  Writeln(Number.Value);
end;

procedure WaitedTogether;
var
  Tasks: array [0..1] of ITask;
begin
  Tasks[0]:= TTask.Run(Work);
  Tasks[1]:= TTask.Run(Work);
  TTask.WaitForAll(Tasks);
end;

procedure TLoader.Start;
begin
  FLoad:= TTask.Run(Work);
  FCancelled:= TTask.Run(Work); // HIT
end;

procedure TLoader.Stop;
begin
  FLoad.Wait;
  if Assigned(FCancelled) then FCancelled.Cancel;
end;

end.
