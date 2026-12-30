unit LibD;

interface

type
  TNote = record
    Size: Integer;
  end;

function Tilt(pValue: Integer): Integer;

implementation

function Tilt(pValue: Integer): Integer;
begin
  Result:= pValue;
end;

end.
