unit Types;

interface

uses
  Vcl.Forms;

type
  TBaseForm = class(TForm)
    procedure FormCreate(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TBaseForm.FormCreate(Sender: TObject);
begin
  Tag:= 1;
end;

end.
