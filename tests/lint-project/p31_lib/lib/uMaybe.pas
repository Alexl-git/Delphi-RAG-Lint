unit uMaybe;

interface

type
  TMaybe<T> = record
  private
    FHas: Boolean;
  public
    procedure Reset;
    function IsNull: Boolean;
  end;

implementation

procedure TMaybe<T>.Reset;
begin
  FHas := False;
end;

function TMaybe<T>.IsNull: Boolean;
begin
  Result := not FHas;
end;

end.