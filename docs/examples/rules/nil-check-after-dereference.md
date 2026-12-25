---
rule: nil-check-after-dereference
units: System.Classes
---

# nil-check-after-dereference

The reference is used first, so a nil fails there and the check never helps. Either the check is in the wrong place or it is not needed.

## Wrong

```pascal
procedure Clear(AList: TStringList);
begin
  AList.Clear;
  if AList <> nil then
    AList.Add('empty');
end;
```

## Right

```pascal
procedure Clear(AList: TStringList);
begin
  if AList <> nil then
  begin
    AList.Clear;
    AList.Add('empty');
  end;
end;
```
