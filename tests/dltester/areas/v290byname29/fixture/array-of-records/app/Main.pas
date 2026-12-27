// maybe-used-before-assignment: 0
unit Main;

{ TBoxes holds records in Types and classes in the stranger }

interface

uses
  Types;

procedure Show;

implementation

procedure Show;
var
  Boxes: TBoxes;
begin
  with Boxes[0] do Width:= 1;
end;

end.
