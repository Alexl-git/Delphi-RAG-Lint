unit AfUnit;

interface

procedure RunAll;

implementation

procedure Count(const pA: TArray<Integer>);
var
  I, N: Integer;
begin
  N:= 0;
  for I:= 0 to High(pA) + 1 do
    Inc(N);
  if N < 0 then Exit;
end;

procedure RunAll;
begin
  Count(nil);
end;

end.
