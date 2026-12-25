unit uFontOwn;

interface

uses
  Vcl.Forms;

type
  TFontOwn = class(TForm)
    procedure FormCreate(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TFontOwn.FormCreate(Sender: TObject);
begin
  if Screen.Fonts.IndexOf(Font.Name) < 0 then
    Font.Name := 'Segoe UI';
end;

end.
