---
rule: unsigned-loop-wraps-at-zero
---

# unsigned-loop-wraps-at-zero

`ACount - 1` is -1 when there is nothing to do. As a `Cardinal` that is 4294967295, so the loop does not stay away: it starts, and runs until it hits memory that is not there. With an `Integer` counter the same loop does nothing.

Off by default: all 23 places found in 13 code bases were read, and in 9 of them the number can be 0 (39 %). In the others something outside the routine keeps it above 0.

## Wrong

```pascal
procedure ClearBytes(AData: PByte; ACount: Cardinal);
var
  I: Cardinal;
begin
  for I := 0 to ACount - 1 do
  begin
    AData^ := 0;
    Inc(AData);
  end;
end;
```

## Right

```pascal
procedure ClearBytes(AData: PByte; ACount: Integer);
var
  I: Integer;
begin
  for I := 0 to ACount - 1 do
  begin
    AData^ := 0;
    Inc(AData);
  end;
end;
```
