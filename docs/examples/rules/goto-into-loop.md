---
rule: goto-into-loop
---

# goto-into-loop

The jump skips the start of the for loop: the counter has no value yet, so the loop runs an unknown number of times and can read outside the array.

## Wrong

```pascal
function SumFrom(const AValues: array of Integer; ASkipFirst: Boolean): Integer;
label
  NextValue;
var
  Index: Integer;
begin
  Result := 0;
  if ASkipFirst then goto NextValue;
  for Index := 0 to High(AValues) do
  begin
    Result := Result + AValues[Index];
    NextValue:
  end;
end;
```

## Right

```pascal
function SumFrom(const AValues: array of Integer; ASkipFirst: Boolean): Integer;
var
  Index: Integer;
begin
  Result := 0;
  for Index := Ord(ASkipFirst) to High(AValues) do
    Result := Result + AValues[Index];
end;
```
