---
rule: type-name-suffix
---

# type-name-suffix

An attribute is written without the suffix, as in [Name], so its class name should end in Attribute.

## Wrong

```pascal
type
  TTableName = class(TCustomAttribute)
  end;
```

## Right

```pascal
type
  TableNameAttribute = class(TCustomAttribute)
  end;
```
