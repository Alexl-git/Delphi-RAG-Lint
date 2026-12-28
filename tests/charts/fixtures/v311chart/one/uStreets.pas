unit uStreets;

interface

uses
  System.SysUtils, FireDAC.Comp.Client;

type
  TStreets = class
  strict private
    FBook: TFDConnection;
    FQuery: TFDQuery;
    FTimes: Integer;
    function Clean(const pText: string): string;
  public
    procedure Rename(const pOld, pNew: string);
    procedure RemoveOrder(pId: Integer);
    procedure CountOrders;
    function Load: Boolean;
    function Caption: string;
  end;

implementation

function TStreets.Clean(const pText: string): string;
begin
  Result:= pText.Replace('"', '');
end;

procedure TStreets.Rename(const pOld, pNew: string);
begin
  FBook.StartTransaction;
  FBook.ExecSQL('update ORDERS ' +
    'set STREET = :S ' +
    'where STREET = :O', [Clean(pNew), Clean(pOld)]);
  FBook.Commit;
end;

procedure TStreets.RemoveOrder(pId: Integer);
begin
  FBook.ExecSQL('DELETE FROM ORDERS WHERE ID = :ID', [pId]);
end;

procedure TStreets.CountOrders;
begin
  FTimes:= FBook.ExecSQLScalar('SELECT COUNT(ID) FROM ORDERS');
end;

function TStreets.Load: Boolean;
begin
  FQuery.SQL.Text:= 'SELECT * ' +
    'FROM ORDERS';
  FQuery.Open;
  Result:= not FQuery.Eof;
end;

function TStreets.Caption: string;
begin
  Result:= Format('%d orders', [FTimes]);
end;

end.
