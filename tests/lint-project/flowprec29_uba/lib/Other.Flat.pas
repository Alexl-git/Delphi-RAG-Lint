unit Other.Flat;

interface

function Measure(AHandle: Integer; AFitted: Integer): Integer;

implementation

function Measure(AHandle: Integer; AFitted: Integer): Integer;
begin
  Result := AHandle + AFitted;
end;

end.
