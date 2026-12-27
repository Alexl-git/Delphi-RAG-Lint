unit Vcl.StdCtrls;

interface

uses
  Vcl.Controls;

type
  TCustomLabel = class(TGraphicControl)
  protected
    property AutoSize: Boolean read FAutoSize write FAutoSize default True;
  end;
  TLabel = class(TCustomLabel)
  published
    property Align;
    property AutoSize;
    property Caption;
    property Font;
    property ParentFont;
    property WordWrap;
    property FocusControl: TWinControl read FFocusControl write FFocusControl;
    property Color;
    property Transparent: Boolean read FTransparent write FTransparent;
  end;
  TCustomStaticText = class(TWinControl)
  protected
    property AutoSize: Boolean read FAutoSize write FAutoSize default True;
  end;
  TStaticText = class(TCustomStaticText)
  published
    property AutoSize;
    property Caption;
    property Font;
  end;
  TButtonControl = class(TWinControl)
  end;
  TCustomButton = class(TButtonControl)
  end;
  TButton = class(TCustomButton)
  published
    property Caption;
    property Font;
    property ImageIndex: Integer read FImageIndex write FImageIndex default -1;
    property WordWrap;
  end;
  TCustomCheckBox = class(TButtonControl)
  end;
  TCheckBox = class(TCustomCheckBox)
  published
    property Caption;
    property Font;
    property WordWrap;
  end;
  TRadioButton = class(TButtonControl)
  published
    property Caption;
    property Font;
    property WordWrap;
  end;
  TCustomGroupBox = class(TCustomControl)
  end;
  TGroupBox = class(TCustomGroupBox)
  published
    property Caption;
    property Font;
  end;
  TCustomSpeedButton = class(TGraphicControl)
  end;
  TSpeedButton = class(TCustomSpeedButton)
  published
    property Caption;
    property Font;
  end;
  TCustomEdit = class(TWinControl)
  end;
  TEdit = class(TCustomEdit)
  published
    property Color;
    property Font;
    property Text: string read FText write FText;
  end;

implementation

end.
