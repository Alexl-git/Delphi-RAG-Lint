---
rule: loop-var-after-loop
units: System.SysUtils, System.Classes
---

# loop-var-after-loop

After a for loop that ran to its end the loop variable has no defined value. When the name is not found, this function returns an index that looks valid or lies behind the list.

## Wrong

```pascal
function IndexOfName(ANames: TStrings; const AName: string): Integer;
var
  I: Integer;
begin
  for I := 0 to ANames.Count - 1 do
    if SameText(ANames[I], AName) then
      Break;
  Result := I;
end;
```

## Right

```pascal
function IndexOfName(ANames: TStrings; const AName: string): Integer;
var
  I: Integer;
begin
  for I := 0 to ANames.Count - 1 do
    if SameText(ANames[I], AName) then
      Exit(I);
  Result := -1;
end;
```

## Delphi 5

`Exit(I)` does not exist there. Set `Result := -1` before the loop, and in the loop write `begin Result := I; Exit; end`.
