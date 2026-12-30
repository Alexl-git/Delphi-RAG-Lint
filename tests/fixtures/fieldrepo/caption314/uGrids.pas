unit uGrids;

interface

uses
  Forms, DB, DBTables, Grids;

type
  TfrmGrids = class(TForm)
    tblG: TTable;
    dsG: TIBCDataSource;
  end;

implementation

{$R *.dfm}

end.
