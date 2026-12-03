unit Capture;

interface

uses
  System.Threading;

procedure Go;

implementation

procedure Use(pV: Integer);
begin
end;

procedure Go;
var
  X, Y, Z, I, W: Integer;
  T: ITask;
begin
  X := 1;
  TTask.Run(procedure begin Use(X); end);  // FIRE task-captures-modified-local
  X := 2;
  Y := 1;
  T := TTask.Run(procedure begin Use(Y); end);
  T.Wait;
  Y := 2;
  Z := 5;
  TTask.Run(procedure
    var
      Z: Integer;
    begin
      Z := 1;
      Use(Z);
    end);
  Z := 6;
  for I := 1 to 3 do
  begin
    TTask.Run(procedure begin Use(W); end);
    W := W + 1;
  end;
end;

end.
