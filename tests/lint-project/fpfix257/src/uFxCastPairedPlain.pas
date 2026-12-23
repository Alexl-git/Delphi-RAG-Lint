unit uFxCastPairedPlain;

{ unsafe-typecast-without-is: POSITIVE CONTROL -- Y is NOT X (it is reassigned from another object), so the guard on X says nothing about Y. }

interface

type
  TFxBase = class
  end;

  TFxWidget = class(TFxBase)
    procedure Run;
  end;

procedure UseOther(AX, AOther: TFxBase);

implementation

procedure TFxWidget.Run;
begin
end;

procedure UseOther(AX, AOther: TFxBase);
var
  Y: TFxBase;
begin
  Y:= AX;
  Y:= AOther;
  if AX is TFxWidget then
    TFxWidget(Y).Run;
end;

end.