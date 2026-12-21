unit FgB;

interface

procedure RunB;

implementation

uses
  System.StrUtils;

function Locate(const pText: string): Integer;
begin
  Result:= Pos(pText, ';');
  Result:= Result + Pos(pText, 'ab');
  Result:= Result + Ord(StartsStr(pText, 'x'));
end;

procedure RunB;
begin
  if Locate('a;b') < 0 then Exit;
end;

end.