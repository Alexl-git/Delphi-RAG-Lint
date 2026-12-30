unit uScaled;

interface

uses
  Classes, Forms, StdCtrls, uSizeConsts;

type
  TScaledForm = class(TForm)
    OkScaledToo: TLabel;
    procedure FormCreate(Sender: TObject);
  end;

var
  ScaledForm: TScaledForm;

implementation

{$R *.dfm}

procedure TScaledForm.FormCreate(Sender: TObject);
begin
  Font.Size := Screen.IconFont.Size + 4;
end;

end.
