unit FocusForm;

// Fixture for setfocus-in-formcreate (RC-D.2). A line that must report ends with "// FIRE <rule>". The sibling
// FocusForm.dfm binds TfrmFocus.FormCreate as OnCreate and FormShow as OnShow.

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls, Vcl.Controls;

type
  TfrmFocus = class(TForm)
    Edit1: TEdit;
    Edit2: TEdit;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
  end;

  TOther = class
    procedure FormCreate(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TfrmFocus.FormCreate(Sender: TObject);
begin
  Edit2.Text := 'x';
  Edit1.SetFocus; // FIRE setfocus-in-formcreate
end;

procedure TfrmFocus.FormShow(Sender: TObject);
begin
  Edit1.SetFocus;
end;

procedure TOther.FormCreate(Sender: TObject);
var
  E: TEdit;
begin
  E.SetFocus;
end;

end.
