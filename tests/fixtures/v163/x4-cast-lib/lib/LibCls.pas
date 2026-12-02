unit LibCls;

interface

type
  TLibList = class(TObject)
  public
    function Add(const S: string): Integer;
    procedure Clear;
  end;

implementation

function TLibList.Add(const S: string): Integer;
begin
  Result:= Length(S);
end;

procedure TLibList.Clear;
begin
end;

end.