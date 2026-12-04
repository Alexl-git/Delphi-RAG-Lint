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
  if pFlag then
  begin
    if GCount > 3 then
      Bump;
  end;
  if pFlag then
  begin // note
    Bump;
  end;
  if GCount > 1 then
  begin
    Bump;
  end; // done
end;
procedure RunAll;
begin
  Fire(True);
end;

end.