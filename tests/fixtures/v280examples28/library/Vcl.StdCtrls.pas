unit Vcl.StdCtrls;

{ Stand-in for the VCL unit: just the declarations the rule examples need. }

interface

uses
  System.Classes, Vcl.Controls;

type
  TCustomLabel = class(TControl)
  private
    FAutoSize: Boolean;
  published
    property AutoSize: Boolean read FAutoSize write FAutoSize default True;
  end;

  TLabel = class(TCustomLabel)
  end;

  TCustomEdit = class(TWinControl)
  private
    FOnChange: TNotifyEvent;
    FReadOnly: Boolean;
    FTabStop: Boolean;
    FText: string;
    FTextHint: string;
  published
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    property ReadOnly: Boolean read FReadOnly write FReadOnly default False;
    property TabStop: Boolean read FTabStop write FTabStop;
    property TextHint: string read FTextHint write FTextHint;
    property Text: string read FText write FText;
  end;

  TEdit = class(TCustomEdit)
  end;

  TCustomButton = class(TWinControl)
  private
    FCancel: Boolean;
    FDefault: Boolean;
    FModalResult: Integer;
    FTabStop: Boolean;
  published
    property Cancel: Boolean read FCancel write FCancel default False;
    property Default: Boolean read FDefault write FDefault default False;
    property ModalResult: Integer read FModalResult write FModalResult default 0;
    property TabStop: Boolean read FTabStop write FTabStop;
  end;

  TButton = class(TCustomButton)
  end;

  TCheckBox = class(TWinControl)
  end;

  TRadioButton = class(TWinControl)
  end;

  TCustomGroupBox = class(TWinControl)
  end;

  TComboBox = class(TWinControl)
  end;

implementation

end.
