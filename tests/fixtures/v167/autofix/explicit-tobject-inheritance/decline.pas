unit RcfUnit;

interface

type
  TShort = class(TObject);

procedure RunAll;

implementation

procedure RunAll;
var
  S: TShort;
begin
  S := TShort.Create;
  S.Free;
end;

end.