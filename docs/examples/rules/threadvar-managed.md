---
rule: threadvar-managed
---

# threadvar-managed

A string or interface in a threadvar is not released when its thread ends, so every thread leaks one.

## Wrong

```pascal
threadvar
  LastMessage: string;

procedure Remember(const AMessage: string);
begin
  LastMessage := AMessage;
end;
```

## Right

```pascal
threadvar
  LastCode: Integer;

procedure Remember(ACode: Integer);
begin
  LastCode := ACode;
end;
```
