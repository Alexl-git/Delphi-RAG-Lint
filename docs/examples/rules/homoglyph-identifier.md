---
rule: homoglyph-identifier
no-proof: the wrong version needs a non-ASCII letter
---

# homoglyph-identifier

A Cyrillic letter looks exactly like a Latin one, but makes another name. A reader sees one variable where the compiler sees two.

## Wrong

```pascal
procedure Count;
var
  Total: Integer;
begin
  // The "o" in this name is the Cyrillic letter U+043E.
  Total := 0;
  Writeln(Total);
end;
```

## Right

```pascal
procedure Count;
var
  Total: Integer;
begin
  Total := 0;
  Writeln(Total);
end;
```
