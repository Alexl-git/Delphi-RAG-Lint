unit Vcl.ComCtrls;

interface

uses
  Vcl.Controls;

type
  TCustomTabControl = class(TWinControl)
  end;
  TTabSheet = class(TWinControl)
  published
    property Caption;
    property Font;
  end;
  TPageControl = class(TCustomTabControl)
  published
    property ActivePage: TTabSheet read FActivePage write FActivePage;
    property Font;
  end;

implementation

end.
