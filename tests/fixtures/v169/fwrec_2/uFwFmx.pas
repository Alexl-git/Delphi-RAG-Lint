unit uFwFmx;

interface

uses
  FMX.Forms, FMX.StdCtrls;

type
  TFwFmxForm = class(TForm)
    Button1: TButton;
    procedure Button1Click(Sender: TObject);
  end;

var
  FwFmxForm: TFwFmxForm;

implementation

{$R *.fmx}

procedure TFwFmxForm.Button1Click(Sender: TObject);
begin
  Button1.Text := 'x';
end;

end.