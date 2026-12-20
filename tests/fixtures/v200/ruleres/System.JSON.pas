unit System.JSON;

{ Stub for LocalTime.pas. }

interface

type
  TJSONObject = class
  public
    procedure AddPair(const AName, AValue: string); overload;
    procedure AddPair(const AName: string; AValue: Int64); overload;
  end;

implementation

procedure TJSONObject.AddPair(const AName, AValue: string);
begin
end;

procedure TJSONObject.AddPair(const AName: string; AValue: Int64);
begin
end;

end.
