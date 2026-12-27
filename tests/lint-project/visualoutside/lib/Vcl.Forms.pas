unit Vcl.Forms;

interface

uses
  Vcl.Controls;

type
  TScrollingWinControl = class(TWinControl)
  end;
  TCustomForm = class(TScrollingWinControl)
  end;
  TForm = class(TCustomForm)
  published
    property Caption;
    property Font;
  end;
  TCustomFrame = class(TScrollingWinControl)
  end;
  TFrame = class(TCustomFrame)
  end;
  TScrollBox = class(TScrollingWinControl)
  end;

implementation

end.
