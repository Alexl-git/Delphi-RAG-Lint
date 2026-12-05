unit RcfTwoUnit;

interface

procedure RunAll;

implementation
var
  GCount: Integer;

procedure RunAll;
begin
        GCount:= 1;
  GCount:= GCount + 1;  // bump
                if GCount > 1 then      Inc(GCount);
end;

end.