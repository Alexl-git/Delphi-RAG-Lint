unit uFtpTls;

interface

procedure Send(const pFile: string);

implementation

uses
  IdFTP, IdExplicitTLSClientServerBase, IdSSLOpenSSL;

procedure Send(const pFile: string);
var
  Ftp: TIdFTP;
begin
  Ftp := TIdFTP.Create(nil);
  try
    Ftp.IOHandler := TIdSSLIOHandlerSocketOpenSSL.Create(Ftp);
    Ftp.UseTLS := utUseExplicitTLS;
    Ftp.Connect;
    Ftp.Put(pFile);
  finally
    Ftp.Free;
  end;
end;

end.
