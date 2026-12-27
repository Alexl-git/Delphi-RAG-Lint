unit Vcl.ComCtrls;

interface

uses
  Vcl.Controls;

type
  TCustomTabControl = class(TWinControl)
  end;
  TPageControl = class(TCustomTabControl)
  published
    property Font;
  end;
  TTabSheet = class(TWinControl)
  published
    property Caption;
    property Font;
  end;

implementation

end.
