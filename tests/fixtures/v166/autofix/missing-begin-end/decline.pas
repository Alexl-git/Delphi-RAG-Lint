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
begin
  if pFlag then Bump;
  if pFlag then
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