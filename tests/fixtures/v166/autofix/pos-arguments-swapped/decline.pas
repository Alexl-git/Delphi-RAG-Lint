unit AfUnit;

interface

procedure RunAll;

implementation

function Locate(const pText: string; pCh: Char): Integer;
begin
  Result:= Pos(';', pText);
  Result:= Result + Pos('ab', pText);
  Result:= Result + Pos(pCh, 'aeiou');
end;

procedure RunAll;
begin
  if Locate('a;b', 'a') < 0 then Exit;
end;

end.