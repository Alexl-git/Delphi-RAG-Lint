unit uFrmOther;

{ D12B fixture: a form with its own qryB (same name as the modules' qryB); it consumes the modules' qryB. }

interface

uses
  System.Classes, Vcl.Forms, Data.DB, FireDAC.Comp.Client;

type
  TFrmOther = class(TForm)
    qryB: TFDQuery;
    procedure FormShow(Sender: TObject);
  end;

var
  FrmOther: TFrmOther;

implementation

uses
  uDmForeign, uDmOwn;

{$R *.dfm}

procedure TFrmOther.FormShow(Sender: TObject);
begin
  DmForeign.qryB.Open;
  DmOwn.qryB.Open;
end;

end.