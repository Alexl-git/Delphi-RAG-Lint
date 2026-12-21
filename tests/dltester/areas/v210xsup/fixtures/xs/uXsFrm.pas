unit uXsFrm;

interface

type
  TXsForm = class(TObject)
    Button1: TObject;
    procedure Button1Click(Sender: TObject);
  private
    FTag: Integer;
  public
    procedure Helper;
  end;

implementation

{$R *.dfm}

procedure TXsForm.Button1Click(Sender: TObject);
begin
end;

procedure TXsForm.Helper;
begin
end;

end.
