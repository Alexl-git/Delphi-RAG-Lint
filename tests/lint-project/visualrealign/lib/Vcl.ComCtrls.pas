unit Vcl.ComCtrls;

interface

uses
  System.Classes, Vcl.Controls;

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
    property ActivePage: TTabSheet read FActive write FActive;
    property Font;
  end;

implementation

end.
