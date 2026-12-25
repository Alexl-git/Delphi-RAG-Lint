---
rule: misleading-indentation
---

# misleading-indentation

Only the first statement belongs to the if. The second runs every time, although the layout says otherwise.

## Wrong

```pascal
procedure Close(AOpen: Boolean; var ACount: Integer);
begin
  if AOpen then
    Writeln('closing');
    Dec(ACount);
end;
```

## Right

```pascal
procedure Close(AOpen: Boolean; var ACount: Integer);
begin
  if AOpen then
  begin
    Writeln('closing');
    Dec(ACount);
  end;
end;
```
