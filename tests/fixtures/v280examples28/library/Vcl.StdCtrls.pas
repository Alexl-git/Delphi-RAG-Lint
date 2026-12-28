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
    FText: string;
  published
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    property Text: string read FText write FText;
  end;

  TEdit = class(TCustomEdit)
  end;

  TCustomButton = class(TWinControl)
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
