---
rule: case-with-too-few-branches
---

# case-with-too-few-branches

A case announces a choice of many. For one value and the rest, an if is shorter and says exactly that.

## Wrong

```pascal
type
  TColorMode = (cmLight, cmDark);

procedure PrintMode(AMode: TColorMode);
begin
  case AMode of
    cmDark: Writeln('dark');
  else
    Writeln('light');
  end;
end;
```

## Right

```pascal
type
  TColorMode = (cmLight, cmDark);

procedure PrintMode(AMode: TColorMode);
begin
  if AMode = cmDark then
    Writeln('dark')
  else
    Writeln('light');
end;
```
