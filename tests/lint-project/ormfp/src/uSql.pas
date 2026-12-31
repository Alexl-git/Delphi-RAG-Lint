unit uSql;

interface

type
  TLines = class(TObject)
  public
    Text: string;
  end;

  TQuery = class(TObject)
  public
    SQL: TLines;
    procedure Open(const pText: string);
  end;

procedure Ask(pQuery: TQuery; const pTable, pColumn, pValue, pFillers: string);

implementation

uses
  System.SysUtils;

procedure TQuery.Open(const pText: string);
begin
end;

procedure Ask(pQuery: TQuery; const pTable, pColumn, pValue, pFillers: string);
begin
  pQuery.SQL.Text:= Format('SELECT 1 FROM %s WHERE %s = :KEYVAL', [pTable, pColumn]); // HIT sql-injection-format
  pQuery.SQL.Text:= Format('INSERT INTO %s (%s) VALUES (:KEYVAL%s)', [pTable, pColumn, pFillers]); // HIT sql-injection-format
  pQuery.Open(Format('SELECT COUNT(*) FROM %s WHERE NOT %s', [pTable, pValue])); // HIT sql-injection-format
  pQuery.SQL.Text:= Format('SELECT 1 FROM %s WHERE NAME = ''%s''', [pTable, pValue]); // HIT sql-injection-format
  pQuery.SQL.Text:= Format('SELECT 1 FROM T WHERE %1:s = %0:s', [pValue, pColumn]); // HIT sql-injection-format
  pQuery.SQL.Text:= Format('SELECT 1 FROM T WHERE AGE BETWEEN 1 AND %s', [pValue]); // HIT sql-injection-format
  pQuery.Open(Format('EXECUTE BLOCK AS BEGIN FOR %0:s INTO %1:s DO INSERT INTO %2:s VALUES (%1:s%3:s); END', [pValue, pColumn, pTable, pFillers])); // HIT sql-injection-format
  pQuery.Open(Format('SELECT 1 FROM T WHERE NAME LIKE ''%s%%''', [pValue])); // HIT sql-injection-format
  pQuery.SQL.Text:= Format('SELECT 1 FROM T WHERE NAME = %s', [QuotedStr(pValue)]);
end;

end.
