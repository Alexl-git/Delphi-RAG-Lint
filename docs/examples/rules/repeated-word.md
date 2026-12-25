---
rule: repeated-word
---

# repeated-word

A doubled word in a comment is a small editing slip that stays for years because nobody rereads it.

## Wrong

```pascal
// Returns the the area of a rectangle.
function Area(AWidth, AHeight: Integer): Integer;
begin
  Result := AWidth * AHeight;
end;
```

## Right

```pascal
// Returns the area of a rectangle.
function Area(AWidth, AHeight: Integer): Integer;
begin
  Result := AWidth * AHeight;
end;
```
