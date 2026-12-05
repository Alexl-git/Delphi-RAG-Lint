unit uCaseOtherUse;

interface

uses
  CaseOther;

function Same(const AValue: Double): Double;
function Loud(const AValue: Double): Double;

implementation

function Same(const AValue: Double): Double;
begin
  Result:= power(AValue);
end;

function Loud(const AValue: Double): Double;
begin
  Result:= POWER(AValue);
end;

end.
