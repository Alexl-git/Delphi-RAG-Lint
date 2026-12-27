// used-before-assignment: 1
unit Main;

{ Print of Types reads its argument, Print of the stranger sets it }

interface

uses
  Types;

procedure Show;

implementation

procedure Show;
var
  Count: Integer;
begin
  Print(Count);
end;

end.
