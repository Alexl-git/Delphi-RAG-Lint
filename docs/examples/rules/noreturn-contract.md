---
rule: noreturn-contract
units: System.SysUtils
scope: project
---

# noreturn-contract

A routine declared noreturn that can return breaks its promise. The compiler and the reader assume that the code after the call never runs.

## Wrong

```pascal
procedure Fail(const AText: string); noreturn;
begin
  if AText <> '' then
    raise EInvalidOpException.Create(AText);
end;
```

## Right

```pascal
procedure Fail(const AText: string); noreturn;
begin
  raise EInvalidOpException.Create(AText);
end;
```
