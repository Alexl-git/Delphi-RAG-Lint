unit uSql;

interface

uses
  System.Classes, System.SysUtils, Data.DB;

type
  TQuery = class
    SQL: TStringList;
    CommandText: string;
    procedure Open;
  end;
  TData = class
    tblOrder: TIntegerField;
    tblCode: TIntegerField;
    tblTitle: TStringField;
  end;
  TOtherData = class
    tblCode: TStringField;
  end;
  TForm1 = class
    DM: TData;
    Edit1: TEdit;
    tblID: TAutoIncField;
    tblName: TStringField;
    tblAny: TField;
    qry: TQuery;
    procedure ByNumber;
    procedure ByName;
    procedure ByAny;
    procedure ByBoth;
    procedure ByModule;
    procedure ByModuleText;
    procedure ByModuleCode;
    procedure Search;
    procedure SearchThenSql;
  end;

implementation

procedure TQuery.Open;
begin
end;

procedure TForm1.ByNumber;
begin
  qry.SQL.Text:= 'SELECT * FROM ORDERS WHERE ID = ' + tblID.AsString; // OK taint-sql-injection
end;

procedure TForm1.ByName;
begin
  qry.SQL.Text:= 'SELECT * FROM ORDERS WHERE NAME = ''' + tblName.AsString + ''''; // HIT taint-sql-injection
end;

procedure TForm1.ByAny;
begin
  qry.SQL.Text:= 'SELECT * FROM ORDERS WHERE ID = ' + tblAny.AsString; // HIT taint-sql-injection
end;

procedure TForm1.ByBoth;
begin
  qry.SQL.Text:= 'SELECT * FROM ORDERS WHERE ID = ' + tblID.AsString + ' AND NAME = ''' + tblName.AsString + ''''; // HIT taint-sql-injection
end;

procedure TForm1.ByModule;
begin
  qry.SQL.Text:= 'SELECT * FROM ORDERS WHERE ID = ' + DM.tblOrder.AsString; // OK taint-sql-injection
end;

procedure TForm1.ByModuleText;
begin
  qry.SQL.Text:= 'SELECT * FROM ORDERS WHERE T = ' + DM.tblTitle.AsString; // HIT taint-sql-injection
end;

procedure TForm1.ByModuleCode;
begin
  qry.SQL.Text:= 'SELECT * FROM ORDERS WHERE C = ' + DM.tblCode.AsString; // HIT taint-sql-injection
end;

procedure TForm1.Search;
var
  Filter: string;
begin
  Filter:= Format('<LDAP://%s>;(sAMAccountName=%s);mail;subtree', ['dc=x', tblName.AsString]);
  qry.CommandText:= Filter; // OK taint-sql-injection
end;

procedure TForm1.SearchThenSql;
var
  Filter: string;
begin
  Filter:= '<LDAP://dc=x>';
  Writeln(Filter);
  Filter:= 'DELETE FROM USERS WHERE NAME = ''' + tblName.AsString + '''';
  qry.CommandText:= Filter; // HIT taint-sql-injection
end;

end.