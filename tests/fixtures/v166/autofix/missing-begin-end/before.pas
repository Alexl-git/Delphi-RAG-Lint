unit AfUnit;

interface

procedure RunAll;

implementation

var
  GCount: Integer;

procedure Bump;
begin
  Inc(GCount);
end;
procedure Fire(pFlag: Boolean);
var
  I: Integer;
begin
  if pFlag then
    Bump;
  if GCount > 1 then
    Bump
  else
    Bump;
  for I:= 1 to 2 do
    Bump;
  while GCount < 9 do
    Bump;
  if pFlag then
    if GCount > 3 then
      Bump;
  if pFlag then // why
    Bump; // trailing comment
  if GCount > 1 then
    Bump else
    Bump;
end;
procedure RunAll;
begin
  Fire(True);
end;

end.