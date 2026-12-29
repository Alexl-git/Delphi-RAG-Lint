unit LibC;

interface

function Weigh(pValue: Integer): Integer;

implementation

function Weigh(pValue: Integer): Integer;
begin
  Result:= pValue * 2;
end;

end.
