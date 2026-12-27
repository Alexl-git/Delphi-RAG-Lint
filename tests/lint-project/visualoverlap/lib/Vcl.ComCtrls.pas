unit Vcl.ComCtrls;

interface

uses
  Vcl.Controls;

type
  TTabSheet = class(TWinControl)
  published
    property Caption;
  end;
  TCustomTabControl = class(TWinControl)
  end;
  TPageControl = class(TCustomTabControl)
  end;

implementation

end.