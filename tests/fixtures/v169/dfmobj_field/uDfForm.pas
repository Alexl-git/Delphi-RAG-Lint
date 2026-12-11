unit uDfForm;

{ v169 DFMOBJ-FIELD fixture: every object of uDfForm.dfm that the form class declares as a published field
  is linked to THAT field symbol; Orphan (in the .dfm, no field) has none. }

interface

uses
  Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;

type
  TDfForm = class(TForm)
    Button1: TButton;
    Panel1: TPanel;
    Button2: TButton;
    procedure Button1Click(Sender: TObject);
  end;

var
  DfForm: TDfForm;

implementation

{$R *.dfm}

procedure TDfForm.Button1Click(Sender: TObject);
begin
  Button2.Caption := Button1.Caption;
end;

end.