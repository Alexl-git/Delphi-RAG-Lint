unit uOrphanN;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls, Vcl.Controls, uOrphan2N;

type
  TfrmOrphanN = class(TForm) // FIRE form-no-ui-path
    btnNext: TButton;
    procedure btnNextClick(Sender: TObject);
  end;

var
  frmOrphanN: TfrmOrphanN;

implementation

{$R *.dfm}

procedure TfrmOrphanN.btnNextClick(Sender: TObject);
begin
  TfrmOrphan2N.Create(Self).ShowModal;
end;

end.
