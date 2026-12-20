unit dbtransport;

interface

uses
  FireDAC.Comp.Client, FireDAC.Phys.MSSQLDef, FireDAC.Phys.MySQLDef, Data.Win.ADODB;

const
  ADO_PLAIN = 'Provider=MSOLEDBSQL;Data Source=db01;Initial Catalog=Sales;Encrypt=False'; {FIRE}
  ADO_OK = 'Provider=MSOLEDBSQL;Data Source=db01;Initial Catalog=Sales;Encrypt=True';
  ADO_LOCAL = 'Provider=MSOLEDBSQL;Data Source=localhost;Initial Catalog=Sales;Encrypt=False';
  ARCHIVE_DEFAULTS = 'Compress=True;Encrypt=False';

implementation

procedure FireDacParams(C: TFDConnection; Http: TObject; const pMode: string);
begin
  C.Params.Add('Encrypt=No'); {FIRE}
  C.Params.Add('ODBCAdvanced=TrustServerCertificate=yes'); {FIRE}
  C.Params.Add('UseSSL=False'); {FIRE}
  C.Params.AddPair('Encrypt', 'No'); {FIRE}
  C.Params.Values['Encrypt'] := 'No'; {FIRE}
  C.Params.Values['IBAdvanced'] := 'config=WireCrypt=Disabled'; {FIRE}
  C.Params.Values['PGAdvanced'] := 'sslmode=disable'; {FIRE}
  C.Params.Values['SSL_WeakValidation'] := 'True'; {FIRE}
  C.Params.Values[S_FD_ConnParam_MSSQL_Encrypt] := S_FD_False; {FIRE}
  (C.Params as TFDPhysMSSQLConnectionDefParams).Encrypt := False; {FIRE}
  (C.Params as TFDPhysMySQLConnectionDefParams).UseSSL := False; {FIRE}
  C.Params.Add('Encrypt=Yes');
  C.Params.Add('ODBCAdvanced=TrustServerCertificate=no');
  C.Params.AddPair('Encrypt', 'Yes');
  C.Params.Values['Encrypt'] := 'Yes';
  C.Params.Values['Encrypt'] := pMode;
  C.Params.Values['IBAdvanced'] := 'config=WireCrypt=Required';
  C.Params.Values['PGAdvanced'] := 'sslmode=verify-full';
  C.Params.Values['SSL_WeakValidation'] := 'False';
  (C.Params as TFDPhysMSSQLConnectionDefParams).Encrypt := True;
end;

procedure AdoStrings(C: TADOConnection; Smtp: TSmtpOptions; Archive: TStringList);
begin
  C.ConnectionString := 'Driver={ODBC Driver 18 for SQL Server};Server=db01;Database=Sales;TrustServerCertificate=yes'; {FIRE}
  C.ConnectionString := 'Provider=SQLNCLI11;Data Source=db01;Use Encryption for Data=False'; {FIRE}
  C.ConnectionString := 'Driver={MySQL ODBC 8.0};Server=db01;SslMode=Disabled'; {FIRE}
  C.ConnectionString := 'Driver={ODBC Driver 18 for SQL Server};Server=db01;Encrypt=yes;TrustServerCertificate=no';
  C.ConnectionString := 'Driver={ODBC Driver 18 for SQL Server};Server=127.0.0.1;TrustServerCertificate=yes';
  C.ConnectionString := 'Driver={ODBC Driver 18 for SQL Server};Server=.\SQLEXPRESS;TrustServerCertificate=yes';
  Smtp.UseSSL := False;
  Archive.Add('Encrypt=No');
  Archive.Values['Encrypt'] := 'No';
end;

end.
