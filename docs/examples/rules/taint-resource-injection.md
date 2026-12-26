---
rule: taint-resource-injection
units: FireDAC.Comp.Client, Web.HTTPApp
scope: project
---

# taint-resource-injection

The other side chooses which database the program opens, on which server, and with which settings.

## Wrong

```pascal
procedure OpenCustomer(AConn: TFDConnection; ARequest: TWebRequest);
begin
  var Name: string := ARequest.QueryFields.Values['db'];
  AConn.Params.Database := Name;
  AConn.Open;
end;
```

## Right

```pascal
const
  CUSTOMER_DB = 'Customers';

procedure OpenCustomer(AConn: TFDConnection);
begin
  AConn.Params.Database := CUSTOMER_DB;
  AConn.Open;
end;
```
