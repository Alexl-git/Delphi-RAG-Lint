unit uInterposer;

interface

uses
  Vcl.Forms, Vcl.Grids;

type
  { the usual interposer: a class with the name of its ancestor }
  TStringGrid = class(Vcl.Grids.TStringGrid)
  end;

  { a component of the project whose ancestor is in the library }
  TNamesGrid = class(Vcl.Grids.TStringGrid)
  end;

  TPlainGrid = class
  private
    FRowCount: Integer;
  published
    property RowCount: Integer read FRowCount write FRowCount;
  end;

  TfrmGrid = class(TForm)
    Fancy: TStringGrid;
    Names: TNamesGrid;
    Plain: TPlainGrid;
  end;

implementation

{$R *.dfm}

end.
