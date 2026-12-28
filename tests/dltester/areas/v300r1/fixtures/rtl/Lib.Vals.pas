unit Lib.Vals;
interface
type
  {$SCOPEDENUMS ON}
  TLibMode = (Blank, Full);
  {$SCOPEDENUMS OFF}
  TLibVal = record
  private
    FValue: Integer;
    class function GetBlank: TLibVal; static;
  public
    class property Blank: TLibVal read GetBlank;
  end;
implementation
class function TLibVal.GetBlank: TLibVal;
begin
  Result.FValue:= 0;
end;
end.
