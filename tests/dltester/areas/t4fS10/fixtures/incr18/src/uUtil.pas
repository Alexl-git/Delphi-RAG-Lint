unit uUtil;

interface

type
  TMode = (mdOne, mdTwo);

function Helper(AValue: Integer): Integer;
function Shared(AValue: Integer): Integer;

implementation

function Helper(AValue: Integer): Integer;
begin
  Result := AValue + 1;
end;

function Shared(AValue: Integer): Integer;
begin
  Result := Helper(AValue) * 2;
end;

end.