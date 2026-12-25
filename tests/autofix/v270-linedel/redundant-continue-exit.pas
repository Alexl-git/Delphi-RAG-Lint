unit Fixture;

interface

procedure Run;

implementation

procedure A(X: Integer);
var
  I: Integer;
begin
  for I:= 1 to X do
  begin
    Writeln(I);
    Continue;
  end;
  for I:= 1 to X do
  begin
    Writeln(I); Continue;
  end;
  for I:= 1 to X do
  begin
    Writeln(I);
    Continue; // a note
  end;
  for I:= 1 to X do begin Writeln(I);
    Continue; end;
  for I:= 1 to X do
    if I = 1 then Continue;
  Writeln('end');
  Exit;
end;

procedure Run;
begin
  A(2);
end;

end.
