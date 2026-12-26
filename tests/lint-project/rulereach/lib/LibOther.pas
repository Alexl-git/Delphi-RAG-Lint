unit LibOther;

{ The same name as a proven function of LibText, but this one writes. }

interface

function Twice(pValue: Integer): Integer;

implementation

var
  Last: Integer;

function Twice(pValue: Integer): Integer;
begin
  Last := pValue;
  Result := pValue + Last;
end;

end.
