// object-leak: 1
unit Main;

{ Run is a method of TJob; the stranger has a helper of another class with a Run }

interface

uses
  Types;

procedure Show;

implementation

procedure Show;
var
  Job: TJob;
begin
  Job:= TJob.Create;
  Job.Run;
end;

end.
