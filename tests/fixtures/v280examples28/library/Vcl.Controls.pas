unit Vcl.Controls;

{ Stand-in for the VCL unit: just the declarations the rule examples need. }

interface

uses
  System.Classes;

const
  mrOk = 1;
  mrCancel = 2;

type
  TAlign = (alNone, alTop, alBottom, alLeft, alRight, alClient, alCustom);

  TStyleElements = set of (seFont, seClient, seBorder);

  TFont = class(TPersistent)
  private
    FColor: Integer;
    FHeight: Integer;
    FName: string;
  published
    property Color: Integer read FColor write FColor;
    property Height: Integer read FHeight write FHeight;
    property Name: string read FName write FName;
  end;

  TControl = class(TComponent)
  private
    FAlign: TAlign;
    FColor: Integer;
    FFont: TFont;
    FParentFont: Boolean;
    FStyleElements: TStyleElements;
    FCaption: string;
    FHint: string;
    FHeight: Integer;
    FLeft: Integer;
    FOnClick: TNotifyEvent;
    FTop: Integer;
    FVisible: Boolean;
    FWidth: Integer;
  public
    procedure Invalidate; virtual;
  published
    property Align: TAlign read FAlign write FAlign;
    property Caption: string read FCaption write FCaption;
    property Color: Integer read FColor write FColor;
    property Font: TFont read FFont write FFont;
    property Height: Integer read FHeight write FHeight;
    property Hint: string read FHint write FHint;
    property Left: Integer read FLeft write FLeft;
    property OnClick: TNotifyEvent read FOnClick write FOnClick;
    property ParentFont: Boolean read FParentFont write FParentFont;
    property StyleElements: TStyleElements read FStyleElements write FStyleElements;
    property Top: Integer read FTop write FTop;
    property Visible: Boolean read FVisible write FVisible;
    property Width: Integer read FWidth write FWidth;
  end;

  TWinControl = class(TControl)
  private
    FEnabled: Boolean;
    FTabOrder: Integer;
  published
    property Enabled: Boolean read FEnabled write FEnabled;
    property TabOrder: Integer read FTabOrder write FTabOrder;
  end;

implementation

procedure TControl.Invalidate;
begin
end;

end.
