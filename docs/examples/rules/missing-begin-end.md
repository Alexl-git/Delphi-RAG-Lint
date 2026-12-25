---
rule: missing-begin-end
---

# missing-begin-end

A line added later under the if looks as if it belonged to it, but runs always.

## Wrong

```pascal
procedure Report(AError: Boolean);
begin
  if AError then
    Writeln('error');
end;
```

## Right

```pascal
procedure Report(AError: Boolean);
begin
  if AError then
  begin
    Writeln('error');
  end;
end;
```
