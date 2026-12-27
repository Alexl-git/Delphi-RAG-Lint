// object-leak: 1
unit Main;

{ Check of Types only reads the object, Check of the stranger frees it }

interface

uses
  Types;

procedure Run;

implementation

procedure Run;
var
  Job: TJob;
begin
  Job:= TJob.Create;
  Check(Job);
end;

end.
