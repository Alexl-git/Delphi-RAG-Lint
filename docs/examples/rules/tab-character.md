---
rule: tab-character
---

# tab-character

A TAB is shown with a different width in every editor, and the indentation then looks wrong.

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
