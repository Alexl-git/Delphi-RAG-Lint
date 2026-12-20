unit Shop.Login;

interface

uses
  System.Classes, Vcl.Forms;

type
  /// <summary>Asks for the name of the user.</summary>
  TLoginForm = class(TForm)
    procedure FormShow(Sender: TObject);
  end;

var
  LoginForm: TLoginForm;

implementation

{$R *.dfm}

procedure TLoginForm.FormShow(Sender: TObject);
begin
  Caption:= 'Log in';
end;

end.
