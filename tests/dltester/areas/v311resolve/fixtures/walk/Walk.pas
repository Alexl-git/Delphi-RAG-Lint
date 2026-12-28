unit Walk;

interface

procedure Take(AValue: Integer); overload;
procedure Take(const AValue: string); overload;
procedure Sure;
procedure Doubtful;

implementation

uses
  Nowhere;

procedure Take(AValue: Integer);
begin
end;

procedure Take(const AValue: string);
begin
end;

procedure Sure;
begin
  Take(1);
end;

procedure Doubtful;
begin
  Take(FromNowhere);
end;

end.