unit VmTwin;

{ DATAMOD-2 fixture: two classes of one unit each declare FMem (the ORM3 uGridPopup shape). A reference to FMem in
  the unit counts for both fields: datamodule report lists no unused component. }

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TGridTwin = class
  private
    FMem: TFDMemTable;
  public
    procedure Load;
  end;

  TTreeTwin = class
  private
    FMem: TFDMemTable;
  public
    procedure Load;
  end;

implementation

procedure TGridTwin.Load;
begin
  FMem.Open;
end;

procedure TTreeTwin.Load;
begin
  FMem.Close;
end;

end.
