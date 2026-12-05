unit RcfTwoUnit;

interface

procedure RunAll;

implementation
var
  GCount: Integer;

procedure Bump;
begin
  Inc(GCount);;
end;

procedure Fire(pFlag: Boolean);
begin
  ;
  Bump;
  ;
  begin ; Bump; end;
  try
    Bump;
  finally
    ;
  end;
  if pFlag then Bump;;
  GCount:= GCount + 1;;
  Bump;;;
  Bump; ; Bump;
end;

procedure RunAll;
begin
  Fire(True);
end;

initialization
  ;
  GCount:= 0;
end.