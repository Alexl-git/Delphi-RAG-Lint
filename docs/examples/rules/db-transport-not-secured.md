---
rule: db-transport-not-secured
units: FireDAC.Comp.Client
---

# db-transport-not-secured

The login and all data travel readable through the network. With Encrypt=Yes, and a certificate that is checked, nobody on the way can read or change them.

## Wrong

```pascal
procedure Prepare(AConnection: TFDConnection);
begin
  AConnection.Params.Add('DriverID=MSSQL');
  AConnection.Params.Add('Encrypt=No');
end;
```

## Right

```pascal
procedure Prepare(AConnection: TFDConnection);
begin
  AConnection.Params.Add('DriverID=MSSQL');
  AConnection.Params.Add('Encrypt=Yes');
end;
```
