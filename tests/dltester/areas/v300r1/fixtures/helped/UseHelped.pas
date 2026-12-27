unit UseHelped;
interface
uses
  Lib.Data, Lib.Vals;
type
  TLibVal = Lib.Vals.TLibVal;
  TValHelper = record helper for TLibVal
    function Make: TLibVal;
  end;
  TEvent = class
    FGauge: Integer;
    property TLibGauge: Integer read FGauge;
  end;
  TGaugeHelper = class helper for TLibGauge
    function Zero: Integer;
  end;
  TWork = class
    FValue: Integer;
    procedure Go;
  end;
implementation
function TValHelper.Make: TLibVal;
begin
  Exit(Blank);
end;
function TGaugeHelper.Zero: Integer;
begin
  Result:= Value + Blank;
end;
procedure TWork.Go;
begin
  with TLibGauge.Create do
    Value:= FValue;
end;
end.
