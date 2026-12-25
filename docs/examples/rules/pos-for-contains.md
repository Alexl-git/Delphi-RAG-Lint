---
rule: pos-for-contains
units: System.SysUtils
---

# pos-for-contains

A comparison with zero hides the question. Contains asks it directly.

## Wrong

```pascal
function HasPath(const AName: string): Boolean;
begin
  Result := Pos('\', AName) > 0;
end;
```

## Right

```pascal
function HasPath(const AName: string): Boolean;
begin
  Result := AName.Contains('\');
end;
```

## Delphi 5

String helpers came with Delphi XE3; keep Pos in older versions.
