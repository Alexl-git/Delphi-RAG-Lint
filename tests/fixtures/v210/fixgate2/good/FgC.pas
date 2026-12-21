unit FgC;

interface

procedure RunC;

implementation

uses
  System.StrUtils;

function Locate(const pText: string): Integer;
begin
  Result:= Pos(pText, ';');
  Result:= Result + Pos(pText, 'ab');
  Result:= Result + Ord(StartsStr(pText, 'x'));
end;

procedure RunC;
begin
  if Locate('a;b') < 0 then Exit;
end;

end.