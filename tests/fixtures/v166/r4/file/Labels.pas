unit Labels;

{ Fixture v166 R4 (rule unused-label): a label nothing jumps to reports; one with a goto does not. }

interface

procedure Search;
procedure OnlyDeclared;
procedure Commented;

implementation

procedure Search;
label Done, Spare;  // FIRE unused-label
var
  I: Integer;
begin
  for I := 0 to 9 do
    if Hit(I) then
      goto Done;
  Miss;
Done:
  Report;
end;

procedure OnlyDeclared;
label
  Unused;  // FIRE unused-label
begin
  Work;
end;

procedure Commented;
label Real;  // FIRE unused-label
begin
  // goto Real; is in a comment and does not count: the label is unused
  Work;
  Real: ;
end;

procedure UsedTwice;
label Again;
begin
Again:
  if More then
    goto Again;
end;

end.