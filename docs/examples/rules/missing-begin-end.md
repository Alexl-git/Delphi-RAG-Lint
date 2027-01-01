---
rule: missing-begin-end
config: {"disabled": ["redundant-begin-end"]}
---

# missing-begin-end

Where does a statement end that holds an if, an else and a loop, and to which if does the else belong? begin and end show it. A short body needs none. The opposite opinion, redundant-begin-end, belongs to the profile style; a project chooses one of the two.

## Wrong

```pascal
procedure Report(AError, AFatal: Boolean);
begin
  if AError then
    if AFatal then
      Writeln('fatal error')
    else
      Writeln('error');
end;
```

## Right

```pascal
procedure Report(AError, AFatal: Boolean);
begin
  if AError then
  begin
    if AFatal then
      Writeln('fatal error')
    else
      Writeln('error');
  end;
end;
```
