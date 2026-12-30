unit uBase;

interface

uses
  Forms, DB, DBTables;

type
  TfrmBase = class(TForm)
    tblParts: TTable;
    tblPartsHEAT: TIntegerField;
    tblPartsQTY: TIntegerField;
    dsParts: TDataSource;
    dsLate: TDataSource;
    procedure FormCreate(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TfrmBase.FormCreate(Sender: TObject);
begin
  // dsLate.DataSet := tblNothing;
  dsLate.DataSet := tblParts;
end;

end.
