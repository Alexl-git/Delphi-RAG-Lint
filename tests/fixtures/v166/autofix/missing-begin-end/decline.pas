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
    Bump; { a comment that
    goes on }
  if pFlag then
    Bump
    {$IFDEF NEVER}
    + 1;
    {$ELSE}
    ;
    {$ENDIF}
end;
procedure RunAll;
begin
  Fire(True);
end;

end.