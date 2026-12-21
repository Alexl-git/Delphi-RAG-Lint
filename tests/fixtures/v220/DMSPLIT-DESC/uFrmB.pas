unit uFrmB;

{ D12C fixture: consumes qryB of DmRoot and DmLone. }

interface

uses
  System.Classes, Vcl.Forms, uDmRoot, uDmLone;

type
  TFrmB = class(TForm)
    procedure FormShow(Sender: TObject);
  end;

var
  FrmB: TFrmB;

implementation

{$R *.dfm}

procedure TFrmB.FormShow(Sender: TObject);
begin
  DmRoot.qryB.Open;
  DmLone.qryB.Open;
end;

end.