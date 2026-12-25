unit uZero;

interface

const
  NOT_A_NUMBER = 0.0 / 0.0;
function Boom(pValue: Double): Double;
function Sign(pValue: Integer): Double;

implementation

function Boom(pValue: Double): Double;
begin
  Result := pValue / 0; // HIT
end;

function Sign(pValue: Integer): Double;
begin
  Result := pValue div Abs(pValue);
end;

end.
