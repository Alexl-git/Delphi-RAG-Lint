---
rule: inline-on-large-routine
---

# inline-on-large-routine

The compiler does not expand a routine with a try block. The directive promises a speed-up that never happens.

## Wrong

```pascal
function Sum(ACount: Integer): Integer; inline;
var
  I: Integer;
begin
  Result := 0;
  try
    for I := 1 to ACount do
      Inc(Result, I);
  finally
    Writeln(Result);
  end;
end;
```

## Right

```pascal
function Sum(ACount: Integer): Integer;
var
  I: Integer;
begin
  Result := 0;
  try
    for I := 1 to ACount do
      Inc(Result, I);
  finally
    Writeln(Result);
  end;
end;
```
