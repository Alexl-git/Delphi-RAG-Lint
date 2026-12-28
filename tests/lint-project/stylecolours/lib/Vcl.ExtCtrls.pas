unit Vcl.ExtCtrls;

interface

uses
  Vcl.Controls;

type
  TCustomPanel = class(TCustomControl)
  end;
  TPanel = class(TCustomPanel)
  published
    property Caption;
    property Color;
    property Font;
    property ParentBackground: Boolean read FParentBackground write FParentBackground;
  end;
  TImage = class(TGraphicControl)
  end;

implementation

end.
