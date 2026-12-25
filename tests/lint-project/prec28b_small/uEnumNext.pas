unit uEnumNext;

{ out-param-not-set: an untyped out parameter is filled through a cast (PREC28-B). }

interface

type
  TSlots = array[0..99] of Integer;

function FillThrough(ACount: Integer; out AElements): Integer;
function FillNothing(ACount: Integer; out AElements): Integer; 

implementation

function FillThrough(ACount: Integer; out AElements): Integer;
var
  I: Integer;
begin
  for I := 0 to ACount - 1 do
    TSlots(AElements)[I] := I;
  Result := ACount;
end;

function FillNothing(ACount: Integer; out AElements): Integer; // HIT
begin
  Result := ACount;
end;

end.