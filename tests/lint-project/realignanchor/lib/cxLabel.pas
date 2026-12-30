unit cxLabel;

interface

uses
  System.Classes, Vcl.Controls;

type
  TAlignment = (taLeftJustify, taRightJustify, taCenter);
  TcxAlignmentVert = (taTopJustify, taBottomJustify, taVCenter);
  TcxStyleController = class(TComponent)
  end;
  TcxDefaultEditStyleController = class(TComponent)
  end;
  TcxEditStyle = class(TPersistent)
  published
    property Font: TFont read FFont write FFont;
    property StyleController: TcxStyleController read FController write FController;
  end;
  TcxLabelAlignment = class(TPersistent)
  published
    property Horz: TAlignment read FHorz write FHorz default taLeftJustify;
    property Vert: TcxAlignmentVert read FVert write FVert default taTopJustify;
  end;
  TcxLabelProperties = class(TPersistent)
  published
    property Alignment: TcxLabelAlignment read FAlignment write FAlignment;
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
