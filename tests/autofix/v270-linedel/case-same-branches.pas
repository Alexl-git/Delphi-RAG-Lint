unit Fixture;

interface

procedure Run;

implementation

procedure A(X: Integer);
begin
  case X of
    1: Writeln('low');
    2: Writeln('low');
    3: Writeln('mid'); // a note
    4: Writeln('mid');
    5: Writeln('high');
    6: Writeln('high'); 7: Writeln('seven');
    8: Writeln('high'); // eight
  end;
end;

procedure Run;
var
  I: Integer;
begin
  for I:= 1 to 8 do A(I);
end;

end.
