unit uEnumNext;

{ out-param-not-set: an untyped out parameter is filled through a cast; a dynamic array named by a type arrives empty
  (PREC28-B). }

interface

type
  TSlots = array[0..99] of Integer;
  TPlaces = array of Integer;

function FillThrough(ACount: Integer; out AElements): Integer;
function FillNothing(ACount: Integer; out AElements): Integer; 
procedure Collect(AOn: Boolean; out APlaces: TPlaces);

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

procedure Collect(AOn: Boolean; out APlaces: TPlaces);
begin
  if AOn then
    SetLength(APlaces, 3);
end;

end.