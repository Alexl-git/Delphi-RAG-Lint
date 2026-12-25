unit Vcl.Grids;

interface

type
  TStringGrid = class
  private
    FColCount: Integer;
  published
    property ColCount: Integer read FColCount write FColCount;
  end;

implementation

end.
