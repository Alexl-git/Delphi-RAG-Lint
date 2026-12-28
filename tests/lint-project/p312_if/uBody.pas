unit uBody;

interface

function Twice(AValue: Integer): Integer;

implementation

function Twice(AValue: Integer): Integer;
begin
  Result := AValue * 2;
end;

end.