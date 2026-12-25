unit uFtpPlain;

interface

procedure Send(const pFile: string);

implementation

uses
  IdFTP, IdTelnet, IdExplicitTLSClientServerBase;

procedure Send(const pFile: string);
var
  Ftp: TIdFTP;
begin
  Ftp := TIdFTP.Create(nil); // HIT
  try
    Ftp.UseTLS := utNoTLSSupport;
    Ftp.Connect;
    Ftp.Put(pFile);
  finally
    Ftp.Free;
  end;
end;

procedure Ask;
begin
  TIdTelnet.Create(nil).Connect; // HIT
end;

end.
