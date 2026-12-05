unit CaseMath;

interface

type
  Shade = (shLight, shDark);

  TCaseBase = class
  public
    procedure Paint(shade: Shade); virtual;
  end;

  Widget = class(TCaseBase)
  public
    Items: Integer;
  end;

  TCaseRec = record
    power: Double;
  end;

function Power(const ABase, AExponent: Double): Double;
function Scale(power: Integer): Integer;
procedure Place(widget: Widget);

implementation

procedure TCaseBase.Paint(shade: Shade);
begin
end;

function Power(const ABase, AExponent: Double): Double;
begin
  Result:= ABase * AExponent;
end;

function Scale(power: Integer): Integer;
begin
  Result:= power * 2;
end;

procedure Place(widget: Widget);
begin
end;

end.
