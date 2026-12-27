// used-before-assignment: 1
unit Main;

{ TJob is a class in Types and a record in the stranger }

interface

uses
  Types;

procedure Run;

implementation

procedure Run;
var
  Job: TJob;
begin
  Job.Count:= 1;
end;

end.
