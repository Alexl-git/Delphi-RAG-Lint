---
rule: gettickcount-wraparound
units: Winapi.Windows
---

# gettickcount-wraparound

GetTickCount starts again at zero after 49.7 days. A deadline computed with it then expires at once or never, on the server that has run longest.

## Wrong

```pascal
function TimedOut(AStart, ATimeoutMs: Cardinal): Boolean;
begin
  Result := GetTickCount > AStart + ATimeoutMs;
end;
```

## Right

```pascal
function TimedOut(AStart, ATimeoutMs: UInt64): Boolean;
begin
  Result := GetTickCount64 - AStart > ATimeoutMs;
end;
```

## Delphi 5

GetTickCount64 came with Delphi XE and needs Windows Vista. In Delphi 5 keep both values in Cardinal and compare the difference, never two absolute times. The difference needs overflow checks off ({$Q-}): with them on it raises EIntOverflow after the restart, and the rule then reports it.
