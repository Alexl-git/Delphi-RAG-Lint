---
rule: network-client-without-timeout
units: IdHTTP
---

# network-client-without-timeout

A server that stops answering keeps the calling thread waiting: an Indy client has no limit of its own. In a service the threads run out one by one.

## Wrong

```pascal
function Fetch(const AUrl: string): string;
var
  Client: TIdHTTP;
begin
  Client := TIdHTTP.Create(nil);
  try
    Result := Client.Get(AUrl);
  finally
    Client.Free;
  end;
end;
```

## Right

```pascal
const
  TIMEOUT_MS = 10000;

function Fetch(const AUrl: string): string;
var
  Client: TIdHTTP;
begin
  Client := TIdHTTP.Create(nil);
  try
    Client.ConnectTimeout := TIMEOUT_MS;
    Client.ReadTimeout := TIMEOUT_MS;
    Result := Client.Get(AUrl);
  finally
    Client.Free;
  end;
end;
```
