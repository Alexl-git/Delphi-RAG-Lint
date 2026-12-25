---
rule: sql-like-leading-wildcard
units: FireDAC.Comp.Client
---

# sql-like-leading-wildcard

A pattern that starts with % cannot use an index, so every row of the table is read.

## Wrong

```pascal
procedure Search(AQuery: TFDQuery);
begin
  AQuery.SQL.Text := 'SELECT ID FROM CUSTOMER WHERE NAME LIKE ''%son''';
  AQuery.Open;
end;
```

## Right

```pascal
procedure Search(AQuery: TFDQuery);
begin
  AQuery.SQL.Text := 'SELECT ID FROM CUSTOMER WHERE NAME LIKE ''Jo%''';
  AQuery.Open;
end;
```
