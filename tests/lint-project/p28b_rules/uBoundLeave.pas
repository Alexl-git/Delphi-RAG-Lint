unit uBoundLeave;

interface

procedure Search(pLimit: Integer);
procedure Shrink(pLimit: Integer);

implementation

procedure Search(pLimit: Integer);
var
  I, Last: Integer;
begin
  Last := pLimit;
  for I := 0 to Last do
    if I * I > pLimit then
    begin
      Last := I;
      Break;
    end;
  Writeln(Last);
end;

procedure Shrink(pLimit: Integer);
var
  I, Last: Integer;
begin
  Last := pLimit;
  for I := 0 to Last do // HIT
    if I mod 7 = 3 then
      Last := Last - 1;
  Writeln(Last);
end;

end.
