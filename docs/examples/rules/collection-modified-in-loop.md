---
rule: collection-modified-in-loop
units: System.Classes
---

# collection-modified-in-loop

After Delete the next item moves to the current index and is skipped, and at the end the index lies behind the list. Backwards, nothing moves that was not visited yet.

## Wrong

```pascal
procedure RemoveEmpty(ANames: TStrings);
var
  I: Integer;
begin
  for I := 0 to ANames.Count - 1 do
    if ANames[I] = '' then
      ANames.Delete(I);
end;
```

## Right

```pascal
procedure RemoveEmpty(ANames: TStrings);
var
  I: Integer;
begin
  for I := ANames.Count - 1 downto 0 do
    if ANames[I] = '' then
      ANames.Delete(I);
end;
```
