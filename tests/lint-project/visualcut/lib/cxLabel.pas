unit cxLabel;

interface

uses
  System.Classes, Vcl.Controls;

type
  TcxStyleController = class(TComponent)
  end;
  TcxEditStyleController = class(TcxStyleController)
  end;
  TcxDefaultEditStyleController = class(TComponent)
  end;
  TcxEditStyle = class(TPersistent)
  published
    property Font: TFont read FFont write FFont;
    property StyleController: TcxStyleController read FController write FController;
  end;
  TcxLabelProperties = class(TPersistent)
  published
    property Angle: Integer read FAngle write FAngle default 0;
    property WordWrap: Boolean read FWordWrap write FWordWrap default False;
  end;
  TcxCustomLabel = class(TCustomControl)
  protected
    property AutoSize: Boolean read FAutoSize write FAutoSize default True;
  end;
  TcxLabel = class(TcxCustomLabel)
  published
    property AutoSize;
    property Caption;
    property Properties: TcxLabelProperties read FProperties write FProperties;
    property Style: TcxEditStyle read FStyle write FStyle;
  end;

implementation

end.
