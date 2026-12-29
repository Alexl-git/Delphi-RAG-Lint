unit Days;

interface

type
  TDays = class
    procedure Put(const AValue: Double); overload;
    procedure Put(const AValue: Integer); overload;
    procedure Put(const AValue: TDateTime); overload;
  end;

function Later(const ADate: TDateTime; ADays: Integer): TDateTime;

implementation

function Later(const ADate: TDateTime; ADays: Integer): TDateTime;
begin
  Result:= ADate;
end;

procedure TDays.Put(const AValue: Double);
begin
end;

procedure TDays.Put(const AValue: Integer);
begin
end;

procedure TDays.Put(const AValue: TDateTime);
var
  Day: TDateTime;
begin
  Put(Later(AValue, 1));
  Put(Day);
end;

end.
