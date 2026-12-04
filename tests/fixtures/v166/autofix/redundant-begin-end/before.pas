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
  for I:= 1 to 2 do
  begin
    Bump;
  end;
  if GCount > 1 then
  begin
    Bump;
  end
  else
  begin
    Bump;
  end;
end;
procedure RunAll;
begin
  Fire(True);
end;

end.