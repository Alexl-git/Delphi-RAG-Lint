unit SvFx;

interface

type
  TDataService_ZZTABLE_SERVER = class
  public
    procedure Save;
  end;

implementation

procedure TDataService_ZZTABLE_SERVER.Save;
var
  Q: TObject;
begin
  Q.ParamByName('NAME').Value:= 1;
end;

end.
