---
rule: unsigned-loop-wraps-at-zero
---

# unsigned-loop-wraps-at-zero

`ACount - 1` is -1 when there is nothing to do. As a `Cardinal` that is 4294967295, so the loop does not stay away: it starts, and runs until it hits memory that is not there. With an `Integer` counter the same loop does nothing.

Off by default: 22 places were read, and in 9 of them the number can be 0 (41 %). In the others it is a field or a global value that something else keeps above 0. With `--db` a parameter is not reported when every caller is known and passes a number it compared with 0.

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
