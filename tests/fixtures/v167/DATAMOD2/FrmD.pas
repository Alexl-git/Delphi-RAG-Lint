unit FrmD;

{ DATAMOD-2 fixture form. }

interface

uses
  Vcl.Forms, Data.DB, DmSmall, FrmE, FrmF;

type
  TFrmD = class(TForm)
    dsChain: TDataSource;
  public
    procedure Go;
  end;

var
  FrmD: TFrmD;

implementation

{$R *.dfm}

procedure TFrmD.Go;
begin
  FrmE.Show;
  FrmF.Show;
end;

end.
