unit RcfTwoUnit;

interface

procedure RunAll;

implementation
var
  GCount: Integer;

procedure Bump;
begin
  Inc(GCount);
end;

procedure RunAll;
label
  L1;
begin
  if GCount > 0 then ;
  while GCount > 5 do ;
  Bump;
  {$IFDEF RCF2_NEVER_DEFINED}
  Inc(GCount)
  {$ENDIF}
  ;
  goto L1;
  L1: ;
end;

end.