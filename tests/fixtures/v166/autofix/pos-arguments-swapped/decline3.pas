unit AfUnit;

interface

procedure RunAll;

implementation

uses
  System.StrUtils;

function Locate(const pText: string): Integer;
begin
  Result:= PosEx(pText, ';', 2);
end;

procedure RunAll;
begin
  if Locate('a;b') < 0 then Exit;
end;

end.