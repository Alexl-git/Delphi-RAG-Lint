unit uDateHelp;

{ Date routines of the project itself; rtl-result-discarded marks are in uDropped. }

interface

function IncWeek(ADate: TDateTime; pCount: Integer = 1): TDateTime;
function IncHour(const ADate: TDateTime; pCount: Integer = 1): TDateTime;
procedure IncYear(var ADate: TDateTime);
function IncMinute(var ADate: TDateTime): TDateTime;

implementation

function IncWeek(ADate: TDateTime; pCount: Integer): TDateTime;
begin
  Result := ADate + 7 * pCount;
end;

function IncHour(const ADate: TDateTime; pCount: Integer): TDateTime;
begin
  Result := ADate + pCount / 24;
end;

procedure IncYear(var ADate: TDateTime);
begin
  ADate := ADate + 365;
end;

function IncMinute(var ADate: TDateTime): TDateTime;
begin
  ADate := ADate + 1 / 1440;
  Result := ADate;
end;

end.