unit FrmB;

{ DATAMOD-2 fixture form. }

interface

uses
  Vcl.Forms, Data.DB, DmSmall;

type
  TFrmB = class(TForm)
    dsShared: TDataSource;
    dsPair: TDataSource;
  public
    procedure Go;
  end;

var
  FrmB: TFrmB;

implementation

{$R *.dfm}

procedure TFrmB.Go;
begin
  dmSmall.qryCode.Open;
end;

end.
