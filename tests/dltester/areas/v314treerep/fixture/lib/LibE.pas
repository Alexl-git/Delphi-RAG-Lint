unit LibE;

interface

function Lean(pValue: Integer): Integer;

implementation

function Tilt(pValue: Integer): Integer;
begin
  Result:= pValue + 1;
end;

function Lean(pValue: Integer): Integer;
begin
  Result:= Tilt(pValue);
end;

end.
