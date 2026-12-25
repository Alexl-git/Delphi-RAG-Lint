---
rule: nil-test-does-not-leave
units: System.Classes
---

# nil-test-does-not-leave

The branch only reports the problem. Execution goes on and uses the nil reference.

## Wrong

```pascal
procedure Clear(AList: TStringList);
begin
  if AList = nil then
    Writeln('no list');
  AList.Clear;
end;
```

## Right

```pascal
procedure Clear(AList: TStringList);
begin
  if AList = nil then
  begin
    Writeln('no list');
    Exit;
  end;
  AList.Clear;
end;
```
