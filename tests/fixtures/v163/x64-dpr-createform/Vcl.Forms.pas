unit Vcl.Forms;

interface

type
  TApplication = class(TObject)
  public
    procedure Initialize;
    procedure CreateForm(AClass: TClass; var AReference);
    procedure Run;
  end;

var
  Application: TApplication;

implementation

procedure TApplication.Initialize;
begin
end;

procedure TApplication.CreateForm(AClass: TClass; var AReference);
begin
end;

procedure TApplication.Run;
begin
end;

end.
