---
rule: nested-comment-marker
---

# nested-comment-marker

The first comment was never closed. Everything up to the next closing brace is comment, including real code.

## Wrong

```pascal
procedure Run(var ATotal: Integer; var ACount: Integer);
begin
  ATotal := 0;  { running sum
  ACount := 0;
  { number of items }
  Inc(ATotal);
end;
```

## Right

```pascal
procedure Run(var ATotal: Integer; var ACount: Integer);
begin
  ATotal := 0;  { running sum }
  ACount := 0;
  { number of items }
  Inc(ATotal);
end;
```
