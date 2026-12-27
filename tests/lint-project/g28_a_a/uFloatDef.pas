unit uFloatDef;

interface

function IsDefault(const A: Double): Boolean;
implementation
function IsDefault(const A: Double): Boolean;
var Total, DefaultValue: Double;
begin
  DefaultValue := 0.3;
  Total := A + 0.1 + 0.2;
  Result := Total = DefaultValue; // HIT float-equality-comparison
end;

end.
