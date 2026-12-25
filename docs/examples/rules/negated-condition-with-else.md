---
rule: negated-condition-with-else
---

# negated-condition-with-else

The reader has to negate the condition in the head to know when the else branch runs.

## Wrong

```pascal
procedure Show(AFound: Boolean);
begin
  if not AFound then
    Writeln('missing')
  else
    Writeln('found');
end;
```

## Right

```pascal
procedure Show(AFound: Boolean);
begin
  if AFound then
    Writeln('found')
  else
    Writeln('missing');
end;
```
