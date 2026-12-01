unit LibOther;

// Same name as LibTypes.TLibTwin: the name no longer means exactly one class.
// v162 CASTLIB: a routine named Byte shadows the intrinsic type name.

interface

type
  TLibTwin = class
  end;

function Byte(pValue: Integer): Integer;

implementation

function Byte(pValue: Integer): Integer;
begin
  Result:= pValue;
end;

end.