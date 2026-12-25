unit Fixture;

interface

procedure Run;

implementation

procedure A(X: Integer);
var
  V: Integer;
begin
  if X > 1 then
    V:= 5
  else
    V:= 5;
  Writeln(V);
  if X > 1 then V:= 6 else V:= 6; Writeln('two on a line ', V);
  if X > 1 then
  begin
    Writeln('a');
  end
  else
  begin
    Writeln('a');
  end;
  if X > 1 then
    V:= 7 // a note
  else
    V:= 7; // another
  Writeln(V);
  if X > 1 then
    {$IFDEF ALT}
    V:= 8
    {$ELSE}
    V:= 9
    {$ENDIF}
  else
    V:= 9;
  Writeln(V);
  if X > 0 then
    if X > 1 then
      V:= 3
    else
      V:= 3
  else
    V:= 4;
  Writeln(V);
end;

procedure Run;
begin
  A(0);
  A(1);
  A(3);
end;

end.
