unit Vcl.Controls;

interface

uses
  System.Classes;

type
  TAlign = (alNone, alTop, alBottom, alLeft, alRight, alClient);
  TModalResult = Integer;
  TFont = class(TPersistent)
  published
    property Name: string;
    property Height: Integer;
  end;
  TControl = class(TComponent)
  protected
    property Caption: string read FCaption write FCaption;
    property Font: TFont read FFont write FFont;
    property ParentFont: Boolean read FParentFont write FParentFont default True;
  public
    procedure Show;
    property Align: TAlign read FAlign write FAlign default alNone;
    property Enabled: Boolean read FEnabled write FEnabled default True;
    property Visible: Boolean read FVisible write FVisible default True;
  published
    property Left: Integer read FLeft write FLeft;
    property Top: Integer read FTop write FTop;
    property Width: Integer read FWidth write FWidth;
    property Height: Integer read FHeight write FHeight;
    property Hint: string read FHint write FHint;
  end;
  TGraphicControl = class(TControl)
  end;
  TWinControl = class(TControl)
  public
    procedure SetFocus;
    property TabStop: Boolean read FTabStop write FTabStop;
  end;
  TCustomControl = class(TWinControl)
  end;

implementation

end.
