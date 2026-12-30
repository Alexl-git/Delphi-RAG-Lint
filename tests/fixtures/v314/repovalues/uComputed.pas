unit uComputed;

{ schema-computed-column-written on ORDERS.TOTAL of db.ddl. A line that must report ends with "// FIRE". }

interface

procedure Fields;
procedure Statements;

implementation

uses
  System.SysUtils, Data.DB, FireDAC.Comp.Client;

procedure Fields;
var
  Q: TFDQuery;
  M: TFDMemTable;
begin
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'SELECT * FROM ORDERS';
  Q.Open;
  Q.Edit;
  Q.FieldByName('TOTAL').AsFloat := Q.FieldByName('QTY').AsInteger * 2; // FIRE
  Q.FieldByName('TOTAL').Clear; // FIRE
  Q.FieldByName('QTY').AsInteger := Q.FieldByName('TOTAL').AsInteger;
  Q.Post;
  M := TFDMemTable.Create(nil);
  M.FieldByName('TOTAL').AsFloat := 5;
end;

procedure Statements;
var
  Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'INSERT INTO ORDERS (ID, KIND, TOTAL) VALUES (1, ''retail'', :T)'; // FIRE
  Q.ParamByName('T').AsFloat := 5;
  Q.ExecSQL;
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'UPDATE ORDERS SET QTY = 5, TOTAL = QTY * 2 WHERE ID = 1'; // FIRE
  Q.ExecSQL;
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'INSERT INTO ORDERS (ID, TOTAL) SELECT ID, TOTAL FROM ORDERS'; // FIRE
  Q.ExecSQL;
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'UPDATE ORDERS SET PRICE = 5 WHERE TOTAL = 7';
  Q.ExecSQL;
  Q := TFDQuery.Create(nil);
  Q.SQL.Text := 'UPDATE PLACES SET TOTAL = 7';
  Q.ExecSQL;
end;

end.