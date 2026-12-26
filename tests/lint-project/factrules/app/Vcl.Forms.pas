unit Vcl.Forms;

{ Stand-in for the VCL unit. }

interface

type
  TCustomForm = class
  end;

  TForm = class(TCustomForm)
  end;

  TButton = class
  end;

  TPaintBox = class
  end;

  TEdit = class
  end;

  TComboBox = class
  end;

  TTimer = class
  public
    Enabled: Boolean;
  end;

implementation

end.
