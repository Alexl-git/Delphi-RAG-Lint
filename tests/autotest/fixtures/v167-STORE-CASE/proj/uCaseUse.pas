unit uCaseUse;

interface

uses
  CaseMath;

function Luminance(const AValue: Double): Double;
function Brighten(const AValue: Double): Double;
function Twice(power: Double): Double;

implementation

function Luminance(const AValue: Double): Double;
begin
  Result:= power(AValue, 2.2);
end;

function Brighten(const AValue: Double): Double;
begin
  Result:= Power(AValue, 0.5);
end;

function Twice(power: Double): Double;
begin
  Result:= power * 2;
end;

end.
