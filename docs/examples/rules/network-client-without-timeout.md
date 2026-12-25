---
rule: network-client-without-timeout
units: System.Net.HttpClient
---

# network-client-without-timeout

A server that stops answering keeps the calling thread waiting. In a service the threads run out one by one.

## Wrong

```pascal
function Fetch(const AUrl: string): string;
var
  Client: THTTPClient;
begin
  Client := THTTPClient.Create;
  try
    Result := Client.Get(AUrl).ContentAsString;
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
  Client: THTTPClient;
begin
  Client := THTTPClient.Create;
  try
    Client.ConnectionTimeout := TIMEOUT_MS;
    Client.ResponseTimeout := TIMEOUT_MS;
    Result := Client.Get(AUrl).ContentAsString;
  finally
    Client.Free;
  end;
end;
```
