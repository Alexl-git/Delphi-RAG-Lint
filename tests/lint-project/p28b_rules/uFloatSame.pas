unit uFloatSame;

interface

type
  TDial = class
  private
    FValue: Double;
    FMark: Double;
    procedure SetValue(pValue: Double);
  public
    function AtMark: Boolean;
    property Value: Double read FValue write SetValue;
  end;

function CompareLevels(pA, pB: Double): Integer;

implementation

procedure TDial.SetValue(pValue: Double);
begin
  if FValue <> pValue then
    FValue := pValue;
end;

function TDial.AtMark: Boolean;
begin
  Result := FValue / 3 = FMark; // HIT
end;

function CompareLevels(pA, pB: Double): Integer;
begin
  if pA = pB then
    Result := 0
  else if pA < pB then
    Result := -1
  else
    Result := 1;
end;

end.
