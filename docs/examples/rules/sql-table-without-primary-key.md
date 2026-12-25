---
rule: sql-table-without-primary-key
units: FireDAC.Comp.Client, FireDAC.Stan.Param, Data.DB
---

# sql-table-without-primary-key

Without a primary key the same row can be stored twice, and no single row can be updated or deleted safely.

## Wrong

```pascal
procedure CreatePartTable(AQuery: TFDQuery);
begin
  AQuery.ExecSQL('create table PART (ID integer not null, NAME varchar(60))');
end;
```

## Right

```pascal
procedure CreatePartTable(AQuery: TFDQuery);
begin
  AQuery.ExecSQL('create table PART (ID integer not null primary key, NAME varchar(60))');
end;
```
