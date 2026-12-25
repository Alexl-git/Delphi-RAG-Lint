unit UClaimGates;

interface

type
  TGateHolder = class
  public
    FMode: (gmOne, gmTwo); // HIT type-without-rtti rtti-unavailable
    FDays: set of (gdMon, gdTue); // HIT type-without-rtti rtti-unavailable
    FSpan: array[0..3] of Integer; // HIT type-without-rtti rtti-unavailable
    FCount: Integer; // OK type-without-rtti
    procedure Fill;
  end;

function SumLate(pCount: Integer; const pStart: Variant): Variant;
function SumLateReal(const pItems: array of Variant): Double;
function SumEarly(pCount: Integer; const pStart: Variant): Integer;

implementation

procedure TGateHolder.Fill;
begin
  FMode := gmTwo;
  FDays := [gdMon];
  FSpan[1] := 2;
  FCount := Ord(FMode) + FSpan[1] + Ord(gdTue in FDays);
end;

function SumLate(pCount: Integer; const pStart: Variant): Variant;
var
  I: Integer;
  Total: Variant;
begin
  Total := pStart;
  for I := 1 to pCount do
    Total := Total + I; // HIT variant-arithmetic-in-loop variant-in-loop
  while pCount > 1 do
  begin
    Total := Total * 2; // HIT variant-arithmetic-in-loop variant-in-loop
    Dec(pCount);
  end;
  Result := Total;
end;

function SumLateReal(const pItems: array of Variant): Double;
var
  I: Integer;
  Item: Variant;
begin
  Result := 0;
  for I := 0 to High(pItems) do
  begin
    Item := pItems[I];
    Result := Result + Item; // HIT variant-arithmetic-in-loop variant-in-loop
  end;
end;

function SumEarly(pCount: Integer; const pStart: Variant): Integer;
var
  I: Integer;
begin
  Result := pStart;
  for I := 1 to pCount do
    Result := Result + I; // OK variant-arithmetic-in-loop
end;

end.
