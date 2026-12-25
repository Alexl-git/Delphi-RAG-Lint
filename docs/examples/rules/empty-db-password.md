---
rule: empty-db-password
units: FireDAC.Comp.Client, FireDAC.Stan.Intf
---

# empty-db-password

Everybody who reaches the server is in the database, with all rights of this user. Read the password from a protected place.

## Wrong

```pascal
procedure Connect(AConnection: TFDConnection);
begin
  AConnection.Params.UserName := 'shop';
  AConnection.Params.Password := '';
  AConnection.Open;
end;
```

## Right

```pascal
procedure Connect(AConnection: TFDConnection; const APassword: string);
begin
  AConnection.Params.UserName := 'shop';
  AConnection.Params.Password := APassword;
  AConnection.Open;
end;
```
