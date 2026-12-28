---
rule: missing-begin-end
config: {"disabled": ["redundant-begin-end"]}
---

# missing-begin-end

A line added later under the if looks as if it belonged to it, but runs always. The opposite opinion, redundant-begin-end, belongs to the profile style; a project chooses one of the two.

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
