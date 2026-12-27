// object-leak: 1
unit Main;

{ the thread TWorker of the stranger frees itself, that of Types does not }

interface

uses
  Types;

procedure Run;

implementation

procedure Run;
var
  Worker: TWorker;
begin
  Worker:= TWorker.Create(False);
  Worker.WaitFor;
end;

end.
