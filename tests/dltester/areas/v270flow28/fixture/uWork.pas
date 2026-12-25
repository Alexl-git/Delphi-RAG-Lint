unit uWork;

interface

const
  APP_MSG = $0400 + 100;
  APP_REFRESH = APP_MSG + 1;

procedure LogLine(const S: string);
procedure RunDueItems;
procedure RunDataDisplay;
procedure Recurse(N: Integer);

implementation

procedure LogLine(const S: string);
begin
end;

procedure RunDueItems;
begin
  LogLine('due');
end;

procedure RunDataDisplay;
begin
  LogLine('data');
end;

procedure Recurse(N: Integer);
begin
  if N > 0 then Recurse(N - 1);
end;

end.
