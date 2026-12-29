unit MrTools;

interface

function Twice(pValue: Integer): Integer;
function Pick(pValue: Integer): Integer;

implementation

function Twice(pValue: Integer): Integer;
begin
  Result:= pValue * 2;
end;

function Pick(pValue: Integer): Integer;
begin
  Result:= -pValue;
end;

end.
