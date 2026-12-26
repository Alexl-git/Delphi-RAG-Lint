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

procedure Counts(Conn: TConnection);
begin
  Conn.ExecSQL('UPDATE OR INSERT INTO TALLY (NAME, HITS) VALUES (:N, :H) MATCHING (NAME)');
  Conn.ExecSQL('UPDATE TALLY SET HITS = 0'); // HIT sql-update-delete-without-where
end;

end.