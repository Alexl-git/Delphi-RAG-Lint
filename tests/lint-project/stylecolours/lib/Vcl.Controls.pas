unit Vcl.Controls;

interface

uses
  System.Classes;

type
  TAlign = (alNone, alTop, alBottom, alLeft, alRight, alClient);
  TCaption = string;
  TFont = class(TPersistent)
  published
    property Name: string;
    property Height: Integer;
    property Color: Integer;
  end;
  TControl = class(TComponent)
  protected
    property AutoSize: Boolean read FAutoSize write FAutoSize default False;
    property WordWrap: Boolean read FWordWrap write FWordWrap default False;
    property Caption: TCaption read FCaption write FCaption;
    property Font: TFont read FFont write FFont;
    property Color: Integer read FColor write FColor;
    property ParentFont: Boolean read FParentFont write FParentFont default True;
  public
    procedure Show;
    property Align: TAlign read FAlign write FAlign default alNone;
    property Visible: Boolean read FVisible write FVisible default True;
  published
    property Left: Integer read FLeft write FLeft;
    property Top: Integer read FTop write FTop;
    property Width: Integer read FWidth write FWidth;
    property Height: Integer read FHeight write FHeight;
  end;
  TGraphicControl = class(TControl)
  end;
  TWinControl = class(TControl)
  end;
  TCustomControl = class(TWinControl)
  end;

implementation

end.
