// maybe-used-before-assignment: 0
unit Main;

{ TMode is an enumeration with a helper in Types and a class in the stranger }

interface

uses
  Types;

procedure Show;

implementation

procedure Show;
var
  Mode: TMode;
begin
  Mode:= Mode.FromNumber(1);
  Writeln(Ord(Mode));
end;

end.
