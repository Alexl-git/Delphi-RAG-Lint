unit Stranger;

interface

procedure IncDay(var ADay: TDateTime; ACount: Integer);

implementation

procedure IncDay(var ADay: TDateTime; ACount: Integer);
begin
  ADay:= ADay + ACount;
end;

end.
