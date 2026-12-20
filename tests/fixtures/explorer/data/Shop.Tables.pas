unit Shop.Tables;

// Reads and writes the tables of the shop.

interface

uses
  FireDAC.Comp.Client, Shop.Types;

type
  /// <summary>One connection to the shop database; the old file is C:\Shop\shop.fdb.</summary>
  TShopTables = class
  public
    constructor Create;
  end;

function LoadPieces: TPieces;
procedure SavePieces(pPieces: TPieces);

implementation

constructor TShopTables.Create;
begin
  inherited Create;
end;

function LoadPieces: TPieces;
begin
  var Query:= TFDQuery.Create(nil);
  try
    Query.SQL.Text:= 'SELECT PIECES FROM STOCK';
    Query.Open;
    Result:= Query.Fields[0].AsInteger;
  finally
    Query.Free;
  end;
end;

procedure SavePieces(pPieces: TPieces);
begin
  var Query:= TFDQuery.Create(nil);
  try
    Query.SQL.Text:= 'UPDATE STOCK SET PIECES = :PIECES';
    Query.Params[0].AsInteger:= pPieces;
    Query.ExecSQL;
  finally
    Query.Free;
  end;
end;

end.
