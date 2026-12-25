unit uQuotient;

interface

procedure Halve(pValue, pTotal: Integer);

implementation

procedure Halve(pValue, pTotal: Integer);
var
  Sign, Share: Double;
begin
  Sign := pValue div Abs(pValue);
  Share := pValue div pTotal; // HIT
  Writeln(Sign * Share);
end;

end.
