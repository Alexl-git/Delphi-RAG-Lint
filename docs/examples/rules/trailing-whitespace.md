---
rule: trailing-whitespace
---

# trailing-whitespace

Blanks at the end of a line are invisible and show up as changes in every comparison of two versions.

## Wrong

```pascal
procedure Reset(var ACount: Integer);
begin   
  ACount := 0;
end;
```

## Right

```pascal
procedure Reset(var ACount: Integer);
begin
  ACount := 0;
end;
```
