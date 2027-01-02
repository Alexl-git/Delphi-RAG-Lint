unit uBase;

{ 2.20: a few classes in place of the RTL and the VCL, so that the area needs no library index. }

interface

type
  TObject = class
  end;

  TNotifyEvent = procedure(Sender: TObject) of object;

  TFieldClass = class of TField;

  TField = class
  public
    Size: Integer;
    constructor Create(pSize: Integer); virtual;
  end;

  TMoneyField = class(TField)
  public
    Precision: Integer;
  end;

  TControl = class(TObject)
  public
    Tag: Integer;
  end;

  TCombo = class(TControl)
  public
    ItemIndex: Integer;
    OnChange: TNotifyEvent;
    OnExit: TNotifyEvent;
  end;

  TWideCombo = class(TCombo)
  end;

  TEdit = class(TControl)
  public
    OnExit: TNotifyEvent;
  end;

  TGrid = class(TControl)
  end;

  TcxCustomEdit = class(TControl)
  end;

  TcxCombo = class(TcxCustomEdit)
  public
    ItemIndex: Integer;
  end;

  TFormClass = class of TForm;

  TForm = class(TControl)
  end;

implementation

constructor TField.Create(pSize: Integer);
begin
  inherited Create;
  Size:= pSize;
end;

end.
