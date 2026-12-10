unit uPurCyc;

interface

function Ping(AValue: Integer): Integer;
function Pong(AValue: Integer): Integer;

implementation

uses
  uPurA;

function Ping(AValue: Integer): Integer;
begin
  if AValue > 0 then Result := Pong(AValue - 1)
  else Result := 0;
end;

function Pong(AValue: Integer): Integer;
begin
  if AValue > 0 then Result := Ping(AValue - 1)
  else Result := Leaf(AValue);
end;

end.