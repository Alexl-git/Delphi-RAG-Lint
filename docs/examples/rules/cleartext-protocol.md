---
rule: cleartext-protocol
units: System.Net.HttpClient, IdFTP
also: network-client-without-timeout
---

# cleartext-protocol

FTP sends the name, the password and the file readable for everybody on the way. HTTPS (or SFTP) encrypts all of it.

## Wrong

```pascal
procedure Upload(const AHost, AFileName: string);
var
  Ftp: TIdFTP;
begin
  Ftp := TIdFTP.Create(nil);
  try
    Ftp.Host := AHost;
    Ftp.Connect;
    Ftp.Put(AFileName);
  finally
    Ftp.Free;
  end;
end;
```

## Right

```pascal
procedure Upload(const AHost, AFileName: string);
const
  TimeoutMs = 30_000;
var
  Client: THTTPClient;
begin
  Client := THTTPClient.Create;
  try
    Client.ConnectionTimeout := TimeoutMs;
    Client.Put('https://' + AHost + '/upload', AFileName);
  finally
    Client.Free;
  end;
end;
```
