---
rule: redundant-cast
units: System.Classes
---

# redundant-cast

A cast to the type the value already has does nothing. It suggests a conversion that is not there and hides a later change of the type.

## Wrong

```pascal
procedure AddHeader(ALines: TStringList);
begin
  TStringList(ALines).Add('[General]');
end;
```

## Right

```pascal
procedure AddHeader(ALines: TStringList);
begin
  ALines.Add('[General]');
end;
```
