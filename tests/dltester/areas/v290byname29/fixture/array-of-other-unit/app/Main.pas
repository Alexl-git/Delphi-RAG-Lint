// index-possibly-out-of-range: 1
unit Main;

{ Sizes has 5 elements in Types and 10 in the stranger }

interface

uses
  Types;

procedure Show(const ACounts: array of Integer);

implementation

procedure Show(const ACounts: array of Integer);
var
  I: Integer;
begin
  if Length(ACounts) < 9 then Exit;
  I:= 0;
  while (ACounts[I] = 0) and (I <= 4) do Inc(I);
  Writeln(Sizes[I]);
end;

end.
