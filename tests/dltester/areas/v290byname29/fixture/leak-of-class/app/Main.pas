// object-leak: 1
unit Main;

{ TJob is a class in Types and an interface in the stranger }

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
  Job.Count:= 1;
end;

end.
