unit uFxCastPaired;

{ unsafe-typecast-without-is: Y:= X; if X is TFxWidget then TFxWidget(Y) -- Y is X, the guard covers the cast. }

interface

type
  TFxBase = class
  end;

  TFxWidget = class(TFxBase)
    procedure Run;
  end;

procedure UsePaired(AX: TFxBase);

implementation

procedure TFxWidget.Run;
begin
end;

procedure UsePaired(AX: TFxBase);
var
  Y: TFxBase;
begin
  Y:= AX;
  if AX is TFxWidget then
    TFxWidget(Y).Run;
end;

end.