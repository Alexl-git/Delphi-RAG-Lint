---
rule: local-string-set-empty-at-start
---

# local-string-set-empty-at-start

The compiler sets every local string to an empty text when the routine starts. The line does nothing, and the reader wonders which value it removes.

## Wrong

```pascal
function Joined(const AParts: array of string): string;
var
  Line: string;
  Index: Integer;
begin
  Line := '';
  for Index := 0 to High(AParts) do
    Line := Line + AParts[Index];
  Result := Line;
end;
```

## Right

```pascal
function Joined(const AParts: array of string): string;
var
  Line: string;
  Index: Integer;
begin
  for Index := 0 to High(AParts) do
    Line := Line + AParts[Index];
  Result := Line;
end;
```
