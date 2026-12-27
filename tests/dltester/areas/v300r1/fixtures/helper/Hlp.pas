unit Hlp;
interface
uses
  System.SysUtils;
type
  TPoint3 = record
    X: Integer;
  end;
  TBuilderHelper = class helper for TStringBuilder
  public
    function Append(const AValue: TPoint3): TStringBuilder; overload;
  end;
implementation
function TBuilderHelper.Append(const AValue: TPoint3): TStringBuilder;
begin
  Result:= Self.Append(AValue.X);
end;
end.
