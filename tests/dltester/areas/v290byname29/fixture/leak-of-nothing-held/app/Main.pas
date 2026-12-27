// object-leak: 1
unit Main;

{ TJob is a class in Types and a record in the stranger }

interface

uses
  Types;

procedure Run;

implementation

procedure Run;
begin
  TJob.Create;
end;

end.
