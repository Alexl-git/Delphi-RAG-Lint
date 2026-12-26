---
rule: hungarian-or-short-identifier
units: System.SysUtils
config: {"naming": {"short_identifier_check": true}}
---

# hungarian-or-short-identifier

A type prefix says what the variable holds, not what it is for, and goes stale when the type changes.

## Wrong

```pascal
function Greeting(const AUser: string): string;
var
  strName: string;
begin
  strName := AUser.Trim;
  Result := 'Hello ' + strName;
end;
```

## Right

```pascal
function Greeting(const AUser: string): string;
var
  Name: string;
begin
  Name := AUser.Trim;
  Result := 'Hello ' + Name;
end;
```
