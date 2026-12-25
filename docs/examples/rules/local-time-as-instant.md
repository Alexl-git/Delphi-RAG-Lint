---
rule: local-time-as-instant
units: System.DateUtils, System.SysUtils
scope: project
---

# local-time-as-instant

Local time jumps at the change to and from daylight saving time. Stored or sent, the same moment cannot be told apart.

## Wrong

```pascal
function Stamp: string;
begin
  Result := DateToISO8601(Now);
end;
```

## Right

```pascal
function Stamp: string;
begin
  Result := DateToISO8601(TTimeZone.Local.ToUniversalTime(Now));
end;
```
