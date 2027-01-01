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
  begin
    Bump;
  end;
  if GCount > 1 then
  begin
    Bump
  end
  else
  begin
    Bump;
  end;
  for I:= 1 to 2 do
  begin
    Bump;
  end;
  while GCount < 9 do
  begin
    Bump;
  end;
  if pFlag then
  begin
    if GCount > 3 then
    begin
      Bump;
    end;
  end;
  if pFlag then // why
  begin
    Bump; // trailing comment
  end;
  if GCount > 1 then
  begin
    Bump
  end else
  begin
    Bump;
  end;
end;
procedure RunAll;
begin
  Fire(True);
end;

end.