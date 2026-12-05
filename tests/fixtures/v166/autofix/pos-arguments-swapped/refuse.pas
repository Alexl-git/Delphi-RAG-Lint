unit AfUnit;

interface

procedure RunAll;

implementation

function EndsStr(pCount: Integer; const pSep: string): Boolean;
begin
  Result:= pCount > Length(pSep);
end;

function Locate(pLen: Integer): Boolean;
begin
  Result:= EndsStr(pLen, ';');
end;

procedure RunAll;
begin
  if Locate(3) then Exit;
end;

end.
