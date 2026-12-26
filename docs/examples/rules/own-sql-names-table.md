---
rule: own-sql-names-table
scope: project
---

# own-sql-names-table

A sample of a rule of your own (a query on the index). Only the server may read the table `AUDIT_LOG`; a program that asks for it stops with an access error at the customer, not on the machine of the developer. List your own tables in the query.

## Wrong

```pascal
function LastChangeQuery: string;
begin
  Result := 'SELECT MAX(CHANGED_AT) FROM AUDIT_LOG';
end;
```

## Right

```pascal
function LastChangeQuery: string;
begin
  Result := 'SELECT CHANGED_AT FROM LAST_CHANGE';
end;
```