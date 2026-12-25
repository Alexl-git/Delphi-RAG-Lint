---
rule: local-only-out-arg
units: System.SysUtils
---

# local-only-out-arg

The variable receives a result that nothing reads. Either the result was forgotten or the call with it is not needed.

## Wrong

```pascal
procedure SplitName(const AFull: string; out AFirst: string; out ALast: string);
begin
  AFirst := AFull.Substring(0, 1);
  ALast := AFull.Substring(1);
end;

function FirstName(const AFull: string): string;
var
  Last: string;
begin
  SplitName(AFull, Result, Last);
end;
```

## Right

```pascal
procedure SplitName(const AFull: string; out AFirst: string; out ALast: string);
begin
  AFirst := AFull.Substring(0, 1);
  ALast := AFull.Substring(1);
end;

function Initials(const AFull: string): string;
var
  First: string;
  Last: string;
begin
  SplitName(AFull, First, Last);
  Result := First + Last;
end;
```
