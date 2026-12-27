unit Stray;
interface
var
  fcount: Integer;
procedure registerobserver(const AValue: Integer);
implementation
procedure registerobserver(const AValue: Integer);
begin
  fcount:= AValue;
end;
end.
