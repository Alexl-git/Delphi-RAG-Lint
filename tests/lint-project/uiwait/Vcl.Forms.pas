unit Vcl.Forms;

{ Stand-in for the VCL unit: the fixture is indexed without a platform library. }

interface

type
  TNotifyEvent = procedure(Sender: TObject) of object;

  TCustomForm = class
  end;

  TForm = class(TCustomForm)
  end;

  TDataModule = class
  end;

  TButton = class
  private
    FOnClick: TNotifyEvent;
  public
    property OnClick: TNotifyEvent read FOnClick write FOnClick;
  end;

  TApplication = class
  public
    procedure ProcessMessages;
  end;

var
  Application: TApplication;

implementation

procedure TApplication.ProcessMessages;
begin
end;

end.
