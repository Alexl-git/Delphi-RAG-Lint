unit FocusForm;

// EXT-DFMEV fixture (INBOX-dfm-event-by-method-name): FocusForm.dfm binds OnCreate = FormCreate.
// TfrmFocus is the DFM root class; TOther is an unrelated class with a same-named method.

interface

uses
  System.Classes, Vcl.Forms;

type
  TfrmFocus = class(TForm)
    procedure FormCreate(Sender: TObject);
  end;

  TOther = class
    procedure FormCreate(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TfrmFocus.FormCreate(Sender: TObject);
begin
  Tag := 1;
end;

procedure TOther.FormCreate(Sender: TObject);
begin
end;

end.
