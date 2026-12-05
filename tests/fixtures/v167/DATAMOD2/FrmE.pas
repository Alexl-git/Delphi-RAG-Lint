unit FrmE;

{ DATAMOD-2 fixture form. }

interface

uses
  Vcl.Forms, Data.DB, DmSmall;

type
  TFrmE = class(TForm)
    dsChain: TDataSource;
  public
    procedure Go;
  end;

var
  FrmE: TFrmE;

implementation

{$R *.dfm}

procedure TFrmE.Go;
begin
  Close;
end;

end.
