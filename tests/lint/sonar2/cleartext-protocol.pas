unit CleartextProtocol;

// Fixture of rule cleartext-protocol: a line ending in the FIRE marker comment must report, every other line must stay silent.

interface

implementation

procedure Fetch;
begin
  Get('ftp://example.com/file');  {FIRE}
  Cli.URL := 'telnet://host';  {FIRE}
  FFtp := TIdFTP.Create(nil);  {FIRE}
  FTel := TIdTelnet.Create(Self);  {FIRE}
  Get('sftp://example.com/file');
  Get('ftp://localhost/file');
  Get('https://example.com/file');
end;

end.
