---
rule: cleartext-transport
units: System.Net.HttpClient
---

# cleartext-transport

Everybody between the program and the server can read the answer and change it. One letter in the address switches the encryption on.

## Wrong

```pascal
function LoadPrices(AClient: THTTPClient): string;
begin
  Result := AClient.Get('http://prices.example.com/today').ContentAsString;
end;
```

## Right

```pascal
function LoadPrices(AClient: THTTPClient): string;
begin
  Result := AClient.Get('https://prices.example.com/today').ContentAsString;
end;
```
