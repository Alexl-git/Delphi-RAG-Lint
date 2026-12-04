unit FocusGood;

// Fixture for setfocus-in-formcreate: no report. ActiveControl in OnCreate, a CanFocus guard and a deferred call.

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls, Vcl.Controls;

type
  TfrmGood = class(TForm)
    Edit1: TEdit;
    procedure FormCreate(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TfrmGood.FormCreate(Sender: TObject);
begin
  ActiveControl := Edit1;
  if Edit1.CanFocus then
    Edit1.SetFocus;
  TThread.ForceQueue(nil, procedure begin Edit1.SetFocus; end);
end;

end.
