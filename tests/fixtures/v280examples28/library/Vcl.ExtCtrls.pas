unit Vcl.ExtCtrls;

{ Stand-in for the VCL unit: just the declarations the rule examples need. }

interface

uses
  System.Classes, Vcl.Controls, Vcl.StdCtrls;

type
  TCustomPanel = class(TWinControl)
  end;

  TPanel = class(TCustomPanel)
  end;

  TCustomRadioGroup = class(TWinControl)
  private
    FItemIndex: Integer;
    FItems: TStrings;
  published
    property ItemIndex: Integer read FItemIndex write FItemIndex default -1;
    property Items: TStrings read FItems write FItems;
  end;

  TRadioGroup = class(TCustomRadioGroup)
  end;

  TTimer = class(TComponent)
  private
    FEnabled: Boolean;
    FInterval: Cardinal;
    FOnTimer: TNotifyEvent;
  published
    property Enabled: Boolean read FEnabled write FEnabled;
    property Interval: Cardinal read FInterval write FInterval;
    property OnTimer: TNotifyEvent read FOnTimer write FOnTimer;
  end;

implementation

end.
