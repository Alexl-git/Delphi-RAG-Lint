unit Vcl.Forms;

{ Stand-in for the VCL unit: the fixture is indexed without a platform library. }

interface

type
  TCustomForm = class
  public
    function ShowModal: Integer;
  end;

  TForm = class(TCustomForm)
  end;

  TApplication = class
  public
    procedure ProcessMessages;
    function MessageBox(const Text, Caption: PChar; Flags: Integer): Integer;
  end;

var
  Application: TApplication;

implementation

function TCustomForm.ShowModal: Integer;
begin
  Result:= 0;
end;

procedure TApplication.ProcessMessages;
begin
end;

function TApplication.MessageBox(const Text, Caption: PChar; Flags: Integer): Integer;
begin
  Result:= Flags;
end;

end.
