---
rule: sql-date-primary-key
units: FireDAC.Comp.Client
---

# sql-date-primary-key

Two rows can be written in the same moment, and a date or time as key then refuses the second one.

## Wrong

```pascal
procedure CreateLog(AQuery: TFDQuery);
begin
  AQuery.ExecSQL('create table LOG (CREATED timestamp primary key, TEXT varchar(80))');
end;
```

## Right

```pascal
procedure CreateLog(AQuery: TFDQuery);
begin
  AQuery.ExecSQL('create table LOG (ID bigint primary key, CREATED timestamp, TEXT varchar(80))');
end;
```
