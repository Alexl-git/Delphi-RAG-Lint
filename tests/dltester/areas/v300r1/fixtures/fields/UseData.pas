unit UseData;
interface
uses
  Lib.Data;
type
  TMainForm = class
    QueryNAME: TLibIntField;
    Gauge: TLibGauge;
    procedure Show;
  end;
function MakeBag: TLibBag;
implementation
procedure TMainForm.Show;
var
  X: Integer;
begin
  X:= QueryNAME.AsInteger;
  X:= X + Gauge.Value;
  QueryNAME.AsInteger:= X;
end;
function MakeBag: TLibBag;
begin
  Result:= TLibBag.Create;
end;
end.
