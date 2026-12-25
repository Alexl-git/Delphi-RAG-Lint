---
rule: taint-sql-injection
units: FireDAC.Stan.Param, FireDAC.Comp.Client
scope: project
also: sql-injection-concat
---

# taint-sql-injection

The text comes from outside and becomes part of the SQL statement. A quotation mark in it ends the string, and the rest runs as SQL. A parameter is always only a value.

## Wrong

```pascal
procedure ShowCustomer(AQuery: TFDQuery; const AName: string);
begin
  AQuery.SQL.Text := 'select ID from CUSTOMER where NAME = ''' + AName + '''';
  AQuery.Open;
end;

procedure ShowFromCommandLine(AQuery: TFDQuery);
begin
  ShowCustomer(AQuery, ParamStr(1));
end;
```

## Right

```pascal
procedure ShowCustomer(AQuery: TFDQuery; const AName: string);
begin
  AQuery.SQL.Text := 'select ID from CUSTOMER where NAME = :NAME';
  AQuery.ParamByName('NAME').AsString := AName;
  AQuery.Open;
end;

procedure ShowFromCommandLine(AQuery: TFDQuery);
begin
  ShowCustomer(AQuery, ParamStr(1));
end;
```
