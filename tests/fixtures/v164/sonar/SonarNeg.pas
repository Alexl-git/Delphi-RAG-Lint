unit SonarNeg;

{ v164 S1 negative fixture: near misses of sql-injection-format and weak-tls-version.
  Nothing in this unit may report either rule. }

interface

procedure Run(Q: TFDQuery; C: TIdTCPClient; H: THTTPClient; const X: string; N: Integer);

implementation

procedure Run(Q: TFDQuery; C: TIdTCPClient; H: THTTPClient; const X: string; N: Integer);
begin
  Q.SQL.Text := Format('select * from t where id = %d', [N]);
  Q.SQL.Text := Format('select * from "%s" where id = 1', [X]);
  Q.SQL.Text := Format('select * from t where name = %s', [QuotedStr(X)]);
  Q.SQL.Text := Format('select * from t where id = %s', [IntToStr(N)]);
  Q.SQL.Text := Format('select * from t where kind = %s', ['A']);
  Q.SQL.Text := Format('select gen_id(%s, 1) from rdb$database', [X]);
  Q.SQL.Text := Format('select * from %s where id = 1', [X]);
  Q.SQL.Text := Format('update %s set a = 1 where id = 1', [X]);
  Q.SQL.Text := Format('insert into %s (a) values (1)', [X]);
  Q.SQL.Text := Format('select * from t order by %s', [X]);
  Q.SQL.Text := Format('select %s from t where id = 1', [X]);
  Q.SQL.Text := Format('select a, %s from t where id = 1', [X]);
  Q.SQL.Text := Format('select * from t a join %s b on a.id = b.id', [X]);
  Q.SQL.Text := 'select * from t where name = :name';
  Q.ParamByName('name').AsString := X;
  Q.Open(Format('Opening %s now', [X]));
  Q.SQL.Add(Format('delete %s', [X]));
  Writeln(Format('select * from t where name = %s', [X]));
  C.SSLOptions.Method := sslvTLSv1_2;
  C.SSLOptions.SSLVersions := [sslvTLSv1_2];
  C.SSLOptions.SSLVersions.Add(sslvTLSv1_2);
  C.SSLOptions.Method := sslvSSLv23;
  H.SecureProtocols := [THTTPSecureProtocol.TLS12, THTTPSecureProtocol.TLS13];
  H.UseDefaults := True;
end;

end.
