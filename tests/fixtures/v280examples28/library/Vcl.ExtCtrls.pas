unit Vcl.ExtCtrls;

{ Stand-in for the VCL unit: just the declarations the rule examples need. }

interface

uses
  System.Classes, Vcl.Controls;

type
  TPanel = class(TWinControl)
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
