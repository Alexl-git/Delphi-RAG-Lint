---
rule: lookup-source-filtered
no-proof: the rule needs the field repository of a database application
---

# lookup-source-filtered

A lookup field reads its choices from a dataset that shows only a part of the table. Stored values outside that part appear empty.

## Wrong

```sql
SELECT ID, NAME FROM CUSTOMERS WHERE REGION = :REGION
```

## Right

```sql
SELECT ID, NAME FROM CUSTOMERS
```
