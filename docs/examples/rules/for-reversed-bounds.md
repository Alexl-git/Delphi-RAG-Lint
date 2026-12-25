---
rule: for-reversed-bounds
units: System.Classes
---

# for-reversed-bounds

An ascending loop from a high value to zero does not run at all. downto was meant.

## Wrong

```pascal
procedure RemoveAll(AList: TStrings);
var
  I: Integer;
begin
  for I := AList.Count - 1 to 0 do
    AList.Delete(I);
end;
```

## Right

```pascal
procedure RemoveAll(AList: TStrings);
var
  I: Integer;
begin
  for I := AList.Count - 1 downto 0 do
    AList.Delete(I);
end;
```
