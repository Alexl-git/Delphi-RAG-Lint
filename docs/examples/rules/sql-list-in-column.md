---
rule: sql-list-in-column
units: FireDAC.Comp.Client
---

# sql-list-in-column

A list in one text column cannot be indexed, joined or checked. Each value belongs in its own row.

## Wrong

```pascal
procedure FindTagged(AQuery: TFDQuery);
begin
  AQuery.SQL.Text := 'SELECT ID FROM PART WHERE TAGS LIKE ''%,'' || :TAG || '',%''';
  AQuery.Open;
end;
```

## Right

```pascal
procedure FindTagged(AQuery: TFDQuery);
begin
  AQuery.SQL.Text := 'SELECT PART_ID FROM PART_TAG WHERE TAG = :TAG';
  AQuery.Open;
end;
```
