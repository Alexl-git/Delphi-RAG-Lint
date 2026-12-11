unit uFwVcl;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TFwVclForm = class(TForm)
    Button1: TButton;
    procedure Button1Click(Sender: TObject);
  end;

var
  FwVclForm: TFwVclForm;

implementation

{$R *.dfm}

procedure TFwVclForm.Button1Click(Sender: TObject);
begin
  Button1.Caption := 'x';
end;

end.