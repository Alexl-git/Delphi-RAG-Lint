---
rule: sql-cursor-not-closed
units: FireDAC.Comp.Client
---

# sql-cursor-not-closed

A cursor that is never closed stays open until the transaction ends and holds resources on the server.

## Wrong

```pascal
procedure Count(AQuery: TFDQuery);
begin
  AQuery.ExecSQL('execute block as declare C cursor for (select ID from PART); ' +
    'declare ID integer; begin open C; fetch C into :ID; end');
end;
```

## Right

```pascal
procedure Count(AQuery: TFDQuery);
begin
  AQuery.ExecSQL('execute block as declare C cursor for (select ID from PART); ' +
    'declare ID integer; begin open C; fetch C into :ID; close C; end');
end;
```
