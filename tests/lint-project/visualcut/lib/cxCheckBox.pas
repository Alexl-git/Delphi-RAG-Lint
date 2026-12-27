unit cxCheckBox;

interface

uses
  Vcl.Controls, cxLabel;

type
  TcxCustomCheckBox = class(TCustomControl)
  protected
    property AutoSize: Boolean read FAutoSize write FAutoSize default True;
  end;
  TcxCheckBox = class(TcxCustomCheckBox)
  published
    property AutoSize;
    property Caption;
    property Style: TcxEditStyle read FStyle write FStyle;
  end;

implementation

end.
