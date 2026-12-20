unit Shop.Stock;

interface

uses
  Shop.Types;

type
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used in units: Shop.Orders</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TStockList = class
  private
    FPieces: TPieces;
  public
    constructor Create;
    procedure Take(pPieces: TPieces);
    property Pieces: TPieces read FPieces;
  end;

implementation

uses
  Shop.Tables;

constructor TStockList.Create;
begin
  inherited Create;
  FPieces:= LoadPieces;
end;

procedure TStockList.Take(pPieces: TPieces);
begin
  FPieces:= FPieces - pPieces;
  SavePieces(FPieces);
end;

end.
