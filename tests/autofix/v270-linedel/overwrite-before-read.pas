unit Fixture;

interface

procedure Run;

implementation

procedure A(X: Integer);
var
  V: Integer;
begin
  V:= 1;
  V:= X;
  Writeln(V);
  V:= 1; V:= X + 1;
  Writeln(V);
  V:= 1; // a note
  V:= X + 2;
  Writeln(V);
  if X = 1 then V:= 1;
  V:= X + 3;
  Writeln(V);
  if X = 1 then
    V:= 1;
  V:= X + 4;
  Writeln(V);
  case X of
    1: V:= 1;
  end;
  V:= X + 5;
  Writeln(V);
end;

procedure Run;
begin
  A(2);
end;

end.
