---
rule: hardcoded-connection-string
units: FireDAC.Comp.Client
---

# hardcoded-connection-string

A connection string in the source holds the server name and often the password. Everybody with the executable can read it, and moving the database needs a new build.

## Wrong

```pascal
procedure Connect(AConnection: TFDConnection);
begin
  AConnection.ConnectionString := 'DriverID=MSSQL;Server=db01;User_Name=app;Password=hunter2';
  AConnection.Connected := True;
end;
```

## Right

```pascal
procedure Connect(AConnection: TFDConnection; const AConnectionString: string);
begin
  AConnection.ConnectionString := AConnectionString;
  AConnection.Connected := True;
end;
```
