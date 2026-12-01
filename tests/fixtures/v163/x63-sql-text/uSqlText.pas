unit uSqlText;

interface

uses
  FireDAC.Comp.Client, uSqlConst;

procedure SetSql(Q: TFDQuery);

implementation

const
  C_SQL = 'SELECT ID, NAME FROM CUSTOMER';

function F: string;
begin
  Result := 'X';
end;

procedure SetSql(Q: TFDQuery);
begin
  Q.SQL.Text := 'SELECT * FROM ORDERS';
  Q.SQL.Text := C_SQL;
  Q.SQL.Text := C_SQL + ' WHERE ID = 1';
  Q.SQL.Text := uSqlConst.C_OTHER;
  Q.SQL.Text := F();
  Q.SQL.Text := 'SELECT A ' +
    'FROM ITEMS ' +
    'WHERE A > 0';
end;

end.
