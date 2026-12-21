unit uFrmA;

{ D12C fixture: consumes qryA of DmRoot and DmLone, and qryB of DmSub (a descendant instance). }

interface

uses
  System.Classes, Vcl.Forms, uDmRoot, uDmSub, uDmLone;

type
  TFrmA = class(TForm)
    procedure FormShow(Sender: TObject);
  end;

var
  FrmA: TFrmA;

implementation

{$R *.dfm}

procedure TFrmA.FormShow(Sender: TObject);
begin
  DmRoot.qryA.Open;
  DmLone.qryA.Open;
  DmSub.qryB.Open;
end;

end.