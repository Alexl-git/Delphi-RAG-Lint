// maybe-used-before-assignment: 0
unit Main;

{ TBox is a record in Types and a class in the stranger }

interface

uses
  Types;

procedure Show;

implementation

procedure Show;
var
  Box: TBox;
begin
  Box.Clear;
  Writeln(Box.Width);
end;

end.
