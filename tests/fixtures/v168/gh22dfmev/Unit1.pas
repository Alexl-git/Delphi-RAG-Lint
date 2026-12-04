unit Unit1;

interface

uses Classes, Forms, DB, DBClient;

type
  TForm1 = class(TForm)
    cds: TClientDataSet;
    ds1: TDataSource;
    procedure FormCreate(Sender: TObject);
    procedure cdsBeforeOpen(DataSet: TDataSet);
    procedure cdsAfterScroll(DataSet: TDataSet);
    procedure ed1Change(Sender: TObject);
    procedure compAfterLoaded(Sender: TObject);
    procedure tmrTick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TForm1.FormCreate(Sender: TObject);
begin
end;

procedure TForm1.cdsBeforeOpen(DataSet: TDataSet);
begin
end;

procedure TForm1.cdsAfterScroll(DataSet: TDataSet);
begin
end;

procedure TForm1.ed1Change(Sender: TObject);
begin
end;

procedure TForm1.compAfterLoaded(Sender: TObject);
begin
end;

procedure TForm1.tmrTick(Sender: TObject);
begin
end;

end.
