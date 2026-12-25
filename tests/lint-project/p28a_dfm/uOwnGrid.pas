unit uOwnGrid;

interface

uses
  Vcl.Forms, Vcl.Grids;

type
  { an interposer: the index binds it to itself, its real ancestor is the class of the library }
  TStringGrid = class(Vcl.Grids.TStringGrid)
  end;

  TfrmOwnGrid = class(TForm)
    Fancy: TStringGrid;
  end;

implementation

{$R *.dfm}

end.
