unit uNames;

interface

uses
  System.Classes, System.SysUtils, Data.DB, Vcl.StdCtrls;

type
  TQuery = class
    SQL: TStringList;
    CommandText: string;
    procedure Open(const AText: string);
  end;
  TForm1 = class
    edtSQL: TEdit;
    edtName: TEdit;
    mmText: TMemo;
    tblRelation: TField;
    qry: TQuery;
    procedure FromCatalogue;
    procedure FromCatalogueJoined;
    procedure FromCatalogueQuoted;
    procedure NameAndValue;
    procedure ValueOnly;
    procedure TypedName;
    procedure WholeMemo;
    procedure WholeBox;
    procedure PartBox;
    procedure NameBox;
  end;

implementation

procedure TQuery.Open(const AText: string);
begin
end;

procedure TForm1.FromCatalogue;
begin
  qry.SQL.Text:= Format('SELECT * FROM %s;', [tblRelation.AsString]); // OK taint-sql-injection
end;

procedure TForm1.FromCatalogueJoined;
begin
  qry.SQL.Text:= 'SELECT * FROM ' + tblRelation.AsString; // OK taint-sql-injection
end;

procedure TForm1.FromCatalogueQuoted;
begin
  qry.SQL.Text:= Format('ALTER TRIGGER "%s" ACTIVE', [tblRelation.AsString]); // OK taint-sql-injection
end;

procedure TForm1.NameAndValue;
begin
  qry.SQL.Text:= Format('DELETE FROM %s WHERE CODE = ''%s''', [tblRelation.AsString, tblRelation.AsString]); // HIT taint-sql-injection
end;

procedure TForm1.ValueOnly;
begin
  qry.SQL.Text:= 'SELECT * FROM ORDERS WHERE CODE = ''' + tblRelation.AsString + ''''; // HIT taint-sql-injection
end;

procedure TForm1.TypedName;
begin
  qry.SQL.Text:= 'SELECT * FROM ' + edtName.Text; // HIT taint-sql-injection
end;

procedure TForm1.WholeMemo;
begin
  qry.SQL:= mmText.Lines; // OK taint-sql-injection
end;

procedure TForm1.WholeBox;
begin
  qry.SQL.Text:= edtSQL.Text; // HIT taint-sql-injection
end;

procedure TForm1.PartBox;
begin
  qry.SQL.Text:= 'SELECT * FROM ORDERS WHERE ' + edtSQL.Text; // HIT taint-sql-injection
end;

procedure TForm1.NameBox;
begin
  qry.SQL.Text:= edtName.Text; // HIT taint-sql-injection
end;

end.
