unit Vcl.Buttons;

interface

uses
  Vcl.Controls;

type
  TCustomSpeedButton = class(TGraphicControl)
  end;
  TSpeedButton = class(TCustomSpeedButton)
  published
    property Caption;
    property Font;
  end;

implementation

end.
