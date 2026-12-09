unit uUserB;

interface

uses
  uUtil;

function UseB: Integer;

implementation

function UseB: Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to 3 do
    Result := Result + Shared(I) + Ord(mdTwo);
end;

end.