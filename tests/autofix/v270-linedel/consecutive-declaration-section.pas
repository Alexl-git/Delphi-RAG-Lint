unit Fixture;

interface

procedure Run;

implementation

const
  A = 1;
const
  B = 2;
const C = 3;
const // a note
  D = 4;

procedure Run;
var
  X: Integer;
var
  Y: Integer;
begin
  X:= A + B;
  Y:= C + D;
  Writeln(X + Y);
end;

end.
