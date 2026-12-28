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
    property TabVisible: Boolean read FTabVisible write FTabVisible default True;
  end;
  TPageControl = class(TCustomTabControl)
  published
    property ActivePage: TTabSheet read FActivePage write FActivePage;
  end;

implementation

end.
