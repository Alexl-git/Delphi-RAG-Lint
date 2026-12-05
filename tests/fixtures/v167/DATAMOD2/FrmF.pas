unit FrmF;

{ DATAMOD-2 fixture form. }

interface

uses
  Vcl.Forms, Data.DB, DmSmall;

type
  TFrmF = class(TForm)
    dsChain: TDataSource;
  public
    procedure Go;
  end;

var
  FrmF: TFrmF;

implementation

{$R *.dfm}

procedure TFrmF.Go;
begin
  Close;
end;

end.
