unit uSqlTool;

interface

implementation

procedure Runs(Query1: TQuery; memoSql: TMemo; edtName: TEdit);
begin
  Query1.SQL.Text:= memoSql.Text;
  Query1.SQL.Text:= 'select * from people where name = ''' + edtName.Text + ''''; // HIT taint-sql-injection
end;

procedure Joins(Query1: TQuery; edtWhere: TEdit);
begin
  Query1.SQL.Add('select * from people where ');
  Query1.SQL.Add(edtWhere.Text); // HIT taint-sql-injection
end;

procedure Scripted(Query1: TQuery);
begin
  Query1.SQL.Text:= ParamStr(1); // HIT taint-sql-injection
end;

procedure FillsIn(Query1: TQuery; edtName: TEdit);
var
  Text: string;
begin
  Text:= ReplaceText('select * from people where name = :N', ':N', edtName.Text);
  Query1.SQL.Text:= Text; // HIT taint-sql-injection
end;

procedure AddsLines(Query1: TQuery; edtWhere: TEdit; const Head: string);
begin
  Query1.SQL.Add(Head);
  Query1.SQL.Add(edtWhere.Text); // HIT taint-sql-injection
end;

procedure FillsMacro(Query1: TFDQuery; edtWhere: TEdit);
begin
  Query1.MacroByName('W').AsRaw:= edtWhere.Text; // HIT taint-sql-injection
end;

procedure RunsMemo(Query1: TQuery; memoSql: TMemo);
begin
  Query1.SQL.Clear;
  Query1.SQL.Add(memoSql.Text);
end;

procedure RunsBox(Query1: TQuery; edtName: TEdit);
begin
  Query1.SQL.Text:= edtName.Text; // HIT taint-sql-injection
end;

procedure RunsTyped(Query1: TQuery; Pad: TMemo; edtSql: TEdit);
begin
  Query1.SQL.Text:= Pad.Text;
  Query1.SQL.Text:= Pad.Lines.Text;
  Query1.SQL.Text:= edtSql.Text; // HIT taint-sql-injection
end;

procedure Counts(Conn: TConnection);
begin
  Conn.ExecSQL('UPDATE OR INSERT INTO TALLY (NAME, HITS) VALUES (:N, :H) MATCHING (NAME)');
  Conn.ExecSQL('UPDATE TALLY SET HITS = 0'); // HIT sql-update-delete-without-where
end;

end.