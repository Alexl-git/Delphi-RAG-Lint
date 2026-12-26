unit uSentinel;

interface

const
  NullDate = -700000.0;

function HasLimit(const pValue: Double): Boolean;
function IsKnown(const pValue: TDateTime): Boolean;
function SameRate(const pOld: Double): Boolean;
function Falls(const pSlope: Double): Boolean;

implementation

function CurrentRate: Double;
begin
  Result := 1.1;
end;

function HasLimit(const pValue: Double): Boolean;
begin
  Result := pValue <> NullDate;
end;

function IsKnown(const pValue: TDateTime): Boolean;
begin
  Result := pValue <> -1;
end;

function SameRate(const pOld: Double): Boolean;
begin
  Result := pOld * 2 = 3.3; // HIT
end;

function Falls(const pSlope: Double): Boolean;
begin
  Result := pSlope = -1; // HIT
end;

end.
