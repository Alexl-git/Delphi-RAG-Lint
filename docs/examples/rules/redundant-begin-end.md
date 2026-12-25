---
rule: redundant-begin-end
---

# redundant-begin-end

The brackets around a single statement add two lines and no meaning.

## Wrong

```pascal
procedure Count(AValue: Integer; var APositive: Integer);
begin
  if AValue > 0 then
  begin
    Inc(APositive);
  end;
end;
```

## Right

```pascal
procedure Count(AValue: Integer; var APositive: Integer);
begin
  if AValue > 0 then
    Inc(APositive);
end;
```
