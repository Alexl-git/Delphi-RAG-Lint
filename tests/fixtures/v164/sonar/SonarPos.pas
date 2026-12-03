unit SonarPos;

{ v164 S1 positive fixture: every line marked FIRE must report that rule. }

interface

procedure Run(Q: TFDQuery; C: TIdTCPClient; H: THTTPClient; const X: string; N: Integer);

implementation

procedure Run(Q: TFDQuery; C: TIdTCPClient; H: THTTPClient; const X: string; N: Integer);
begin
  Q.SQL.Text := Format('select * from t where name = %s', [X]);  // FIRE sql-injection-format
  Q.SQL.Add(Format('select * from t where name = ''%s''', [X]));  // FIRE sql-injection-format
  Q.Open(Format('select id from t where a = %s and b = %d', [X, N]));  // FIRE sql-injection-format
  Q.ExecSQL(Format('delete from t where name = %s', [X]));  // FIRE sql-injection-format
  Q.Connection.ExecSQL(Format('update t set a = 1 where name = %s', [X]));  // FIRE sql-injection-format
  Q.SQL.Text := Format('select * from t where a <> %s', [X]);  // FIRE sql-injection-format
  Q.SQL.Text := Format('select * from t where a like %s', [X]);  // FIRE sql-injection-format
  Q.SQL.Text := Format('select * from t where a in (1, %s)', [X]);  // FIRE sql-injection-format
  Q.SQL.Text := Format('insert into t (a) values (%s)', [X]);  // FIRE sql-injection-format
  C.SSLOptions.Method := sslvSSLv3;  // FIRE weak-tls-version
  C.SSLOptions.SSLVersions := [sslvSSLv2, sslvTLSv1_2];  // FIRE weak-tls-version
  C.SSLOptions.SSLVersions := [sslvTLSv1];  // FIRE weak-tls-version
  C.SSLOptions.SSLVersions.Add(sslvTLSv1_1);  // FIRE weak-tls-version
  H.SecureProtocols := [THTTPSecureProtocol.TLS11];  // FIRE weak-tls-version
  H.SecureProtocols := [THTTPSecureProtocol.SSL3, THTTPSecureProtocol.TLS12];  // FIRE weak-tls-version
end;

end.
