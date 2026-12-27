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
  TCustomEdit = class(TWinControl)
  protected
    property AutoSize: Boolean read FAutoSize write FAutoSize default True;
  end;
  TEdit = class(TCustomEdit)
  published
    property AutoSize;
    property Font;
    property ParentFont;
  end;
  TCustomMemo = class(TCustomEdit)
  end;
  TMemo = class(TCustomMemo)
  published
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

implementation

end.
