unit Types;

interface

function IncDay(ADay: TDateTime; ACount: Integer): TDateTime;

implementation

function IncDay(ADay: TDateTime; ACount: Integer): TDateTime;
begin
  Result:= ADay + ACount;
end;

end.
