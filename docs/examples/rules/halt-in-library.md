---
rule: halt-in-library
units: System.SysUtils
---

# halt-in-library

Halt inside a unit ends the whole program from a place the caller cannot see. No caller can report the problem, save data or try something else.

## Wrong

```pascal
procedure CheckConfig(const AFileName: string);
begin
  if not FileExists(AFileName) then
    Halt(1);
end;
```

## Right

```pascal
type
  EConfigMissing = class(Exception);

procedure CheckConfig(const AFileName: string);
begin
  if not FileExists(AFileName) then
    raise EConfigMissing.Create('Missing configuration: ' + AFileName);
end;
```
