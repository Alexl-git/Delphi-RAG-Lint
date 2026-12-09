unit uLeaf;

interface

function LeafCalc(AValue: Integer): Integer;

implementation

function LeafCalc(AValue: Integer): Integer;
var
  Helper: Integer;
  Shared: Integer;
begin
  Helper := AValue * 3;
  Shared := Helper + 1;
  Result := Helper + Shared;
end;

end.