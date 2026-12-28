unit cxButtons;

{ Written for the tests of the rule editor: a button that keeps its picture in a sub-object, with DevExpress names. }

interface

uses
  System.Classes, Vcl.Controls, Vcl.StdCtrls, Vcl.Buttons, dxGDIPlusClasses;

type
  TcxButtonImageOptions = class(TPersistent)
  private
    FGlyph: TdxSmartGlyph;
    FImageIndex: Integer;
    FLayout: TButtonLayout;
    FMargin: Integer;
    FNumGlyphs: Integer;
    FSpacing: Integer;
  published
    property Glyph: TdxSmartGlyph read FGlyph write FGlyph;
    property ImageIndex: Integer read FImageIndex write FImageIndex;
    property Layout: TButtonLayout read FLayout write FLayout;
    property Margin: Integer read FMargin write FMargin;
    property NumGlyphs: Integer read FNumGlyphs write FNumGlyphs;
    property Spacing: Integer read FSpacing write FSpacing;
  end;

  TcxCustomButton = class(TCustomButton)
  private
    FKind: TBitBtnKind;
    FOptionsImage: TcxButtonImageOptions;
  protected
    property Kind: TBitBtnKind read FKind write FKind;
    property OptionsImage: TcxButtonImageOptions read FOptionsImage write FOptionsImage;
  end;

  TcxButton = class(TcxCustomButton)
  published
    property Action;
    property Align;
    property Anchors;
    property Cancel;
    property Caption;
    property Default;
    property Enabled;
    property Font;
    property Hint;
    property Kind;
    property ModalResult;
    property OptionsImage;
    property ParentFont;
    property ShowHint;
    property TabOrder;
    property TabStop;
    property Visible;
    property OnClick;
    property OnEnter;
    property OnExit;
  end;

implementation

end.
