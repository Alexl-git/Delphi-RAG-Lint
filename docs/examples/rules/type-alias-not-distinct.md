---
rule: type-alias-not-distinct
---

# type-alias-not-distinct

A plain alias is the same type. A plan number can be passed where a system number is meant, without any message.

## Wrong

```pascal
type
  TSystemId = Int64;
  TPlanId = TSystemId;
```

## Right

```pascal
type
  TSystemId = Int64;
  TPlanId = type TSystemId;
```
