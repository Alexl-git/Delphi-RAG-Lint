---
rule: abs-of-smallest-integer
units: System.SysUtils
---

# abs-of-smallest-integer

Integer has one more negative value than positive ones, so Abs(Low(Integer)) stays negative. A hash can have that value: once in four billion keys the index is negative and the program fails.

## Wrong

```pascal
function BucketOf(const AKey: string; ABucketCount: Integer): Integer;
begin
  Result := Abs(AKey.GetHashCode) mod ABucketCount;
end;
```

## Right

```pascal
function BucketOf(const AKey: string; ABucketCount: Integer): Integer;
begin
  Result := (AKey.GetHashCode and MaxInt) mod ABucketCount;
end;
```
