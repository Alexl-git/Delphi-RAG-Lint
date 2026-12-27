unit Vcl.ExtCtrls;

interface

uses
  Vcl.Controls;

type
  TCustomPanel = class(TCustomControl)
  end;
  TPanel = class(TCustomPanel)
  published
    property Align;
    property AutoSize;
    property Caption;
    property Font;
  end;
  TBevel = class(TGraphicControl)
  end;
  TIcon = class(TGraphicControl)
  end;

implementation

end.
