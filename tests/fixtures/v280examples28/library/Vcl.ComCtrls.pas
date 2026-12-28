unit Vcl.ComCtrls;

{ Stand-in for the VCL unit: just the declarations the rule examples need. }

interface

uses
  Vcl.Controls;

type
  TTabSheet = class(TWinControl)
  end;

  TCustomTabControl = class(TWinControl)
  end;

  TPageControl = class(TCustomTabControl)
  end;

implementation

end.
