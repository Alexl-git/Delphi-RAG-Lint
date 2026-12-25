---
rule: for-bound-modified-in-body
units: System.SysUtils, System.Classes
---

# for-bound-modified-in-body

Delphi computes the end of a for loop once, before the first pass. Raising the bound inside the loop adds no passes, so the appended items are never handled.

## Wrong

```pascal
procedure ExpandQueue(AQueue: TStrings);
var
  I, Last: Integer;
begin
  Last := AQueue.Count - 1;
  for I := 0 to Last do
    if AQueue[I].EndsWith('/') then
    begin
      AQueue.Add(AQueue[I] + 'index');
      Last := Last + 1;
    end;
end;
```

## Right

```pascal
procedure ExpandQueue(AQueue: TStrings);
var
  I: Integer;
begin
  I := 0;
  while I < AQueue.Count do
  begin
    if AQueue[I].EndsWith('/') then
      AQueue.Add(AQueue[I] + 'index');
    Inc(I);
  end;
end;
```
