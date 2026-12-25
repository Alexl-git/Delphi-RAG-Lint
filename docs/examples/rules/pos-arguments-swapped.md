---
rule: pos-arguments-swapped
---

# pos-arguments-swapped

Pos looks for the first argument inside the second. Swapped, the text is searched inside the short part and is almost never found.

## Wrong

```pascal
function AtPosition(const AAddress: string): Integer;
begin
  Result := Pos(AAddress, '@');
end;
```

## Right

```pascal
function AtPosition(const AAddress: string): Integer;
begin
  Result := Pos('@', AAddress);
end;
```
