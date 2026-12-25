---
rule: first-char-address
---

# first-char-address

An empty string has no first character. @AText[1] then raises a range error, or passes a bad address when range checking is off.

## Wrong

```pascal
function TextStart(const AText: string): PChar;
begin
  Result := @AText[1];
end;
```

## Right

```pascal
function TextStart(const AText: string): PChar;
begin
  Result := PChar(AText);
end;
```
