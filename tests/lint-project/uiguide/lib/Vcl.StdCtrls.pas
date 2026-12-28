unit Vcl.StdCtrls;

interface

uses
  Vcl.Controls;

type
  TCustomLabel = class(TGraphicControl)
  end;
  TLabel = class(TCustomLabel)
  published
    property Caption;
    property Font;
    property ParentFont;
    property FocusControl: TWinControl read FFocusControl write FFocusControl;
  end;
  TButtonControl = class(TWinControl)
  end;
  TCustomButton = class(TButtonControl)
  protected
    property Cancel: Boolean read FCancel write FCancel default False;
    property Default: Boolean read FDefault write FDefault default False;
    property ModalResult: TModalResult read FModalResult write FModalResult default 0;
  end;
  TButton = class(TCustomButton)
  published
    property Cancel;
    property Caption;
    property Default;
    property Font;
    property ModalResult;
    property TabStop;
  end;
  TRadioButton = class(TButtonControl)
  published
    property Caption;
    property Checked: Boolean read FChecked write FChecked default False;
    property Font;
  end;
  TCustomGroupBox = class(TCustomControl)
  end;
  TGroupBox = class(TCustomGroupBox)
  published
    property Caption;
    property Font;
  end;
  TCustomEdit = class(TWinControl)
  end;
  TEdit = class(TCustomEdit)
  published
    property Font;
    property ReadOnly: Boolean read FReadOnly write FReadOnly default False;
    property TabStop;
    property Text: string read FText write FText;
    property TextHint: string read FTextHint write FTextHint;
  end;

implementation

end.
