unit uFrmUser;

{ D12B fixture: consumes the modules' qryA. }

interface

uses
  System.Classes, Vcl.Forms, uDmForeign, uDmOwn;

type
  TFrmUser = class(TForm)
    procedure FormShow(Sender: TObject);
  end;

var
  FrmUser: TFrmUser;

implementation

{$R *.dfm}

procedure TFrmUser.FormShow(Sender: TObject);
begin
  DmForeign.qryA.Open;
  DmOwn.qryA.Open;
end;

end.