unit uPurA;

interface

var
  GCount: Integer;

function Leaf(AValue: Integer): Integer;
function Mid(AValue: Integer): Integer;
function Gone(AValue: Integer): Integer;

implementation

function Leaf(AValue: Integer): Integer;
begin
  Result := AValue + 1;
end;

function Mid(AValue: Integer): Integer;
begin
  Result := Leaf(AValue) * 2;
end;

function Gone(AValue: Integer): Integer;
begin
  GCount := AValue;
  Result := AValue;
end;

end.