// used-before-assignment: 1
unit Main;

{ Abs reads its argument; the stranger has a routine Abs of its own }

interface

uses
  Types;

procedure Show;

implementation

procedure Show;
var
  Count, Size: Integer;
begin
  Size:= Abs(Count);
  Writeln(Size);
end;

end.
