unit uJump;

interface

procedure Jump(N: Integer);

implementation

procedure Jump(N: Integer);
label
  Inside, Before, 5;
var
  I: Integer;
begin
  if N > 3 then goto Inside; // HIT
  Before:
  for I:= 0 to N do
  begin
    if I = 2 then goto Inside;
    Writeln(I);
    Inside:
    Writeln('in');
    if I = 7 then goto Before;
  end;
  while N > 0 do
  begin
    5: Dec(N);
    if N = 4 then goto 5;
  end;
  goto 5; // HIT
end;

end.
