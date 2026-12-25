unit Fixture;

interface

procedure Run;

implementation

procedure A(X: Integer);
var
  B, C: Boolean;
begin
  C:= False;
  if X > 1 then
    B:= True
  else
    B:= False;
  Writeln(B);
  if X > 1 then B:= True else B:= False; Writeln('two on a line ', B);
  if X > 2 then
    B:= True // a note
  else
    B:= False; // another
  Writeln(B);
  if X > 2 then
    B:= False
  else
    B:= True; C:= not C;
  Writeln(B, C);
  if X > 3 then
    {$IFDEF ALT}
    B:= C
    {$ELSE}
    B:= True
    {$ENDIF}
  else
    B:= False;
  Writeln(B);
  if X > 4 then
    if X > 5 then
      B:= True
    else
      B:= False
  else
    Writeln('outer');
  Writeln(B);
end;

procedure Run;
begin
  A(1);
  A(3);
  A(6);
end;

end.
