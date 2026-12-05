unit FrmC;

{ DATAMOD-2 fixture form. }

interface

uses
  Vcl.Forms, Data.DB, DmSmall;

type
  TFrmC = class(TForm)
    dsShared: TDataSource;
  public
    procedure Go;
  end;

var
  FrmC: TFrmC;

implementation

{$R *.dfm}

procedure TFrmC.Go;
begin
  dmSmall.qryCode.Open;
end;

end.
