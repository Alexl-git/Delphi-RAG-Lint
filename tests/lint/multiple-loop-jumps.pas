unit MultipleLoopJumps;

interface

implementation

procedure TwoJumps(pN: Integer);
begin
  for var I: Integer:= 0 to pN do
  begin
    Writeln(pN);  { INT23F: a statement first -- LOOPJUMPS23 ignores LEADING guard clauses }
    if I = 3 then
      Continue;
    if I = 7 then
      Break;
    Writeln(I);
  end;
end;

procedure OneJump(pN: Integer);
begin
  for var I: Integer:= 0 to pN do
  begin
    if I = 7 then
      Break;
    Writeln(I);
  end;
end;

procedure NoJump(pN: Integer);
begin
  for var I: Integer:= 0 to pN do
    Writeln(I);
end;

end.
