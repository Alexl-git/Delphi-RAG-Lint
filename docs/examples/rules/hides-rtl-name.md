---
rule: hides-rtl-name
---

# hides-rtl-name

A declaration with the name of a System routine hides it. Code further down calls the new one and looks as if it called the standard one.

## Wrong

```pascal
function Copy(const AText: string): string;
begin
  Result := AText;
end;
```

## Right

```pascal
function CopyText(const AText: string): string;
begin
  Result := AText;
end;
```
