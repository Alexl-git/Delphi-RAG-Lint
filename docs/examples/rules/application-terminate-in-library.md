---
rule: application-terminate-in-library
units: System.SysUtils, Vcl.Forms
---

# application-terminate-in-library

A unit that does the work should not decide that the program ends. The caller cannot save anything, cannot show a message, and a test program ends in the middle of the tests.

## Wrong

```pascal
procedure CheckLicence(const AFileName: string);
begin
  if not FileExists(AFileName) then
    Application.Terminate;
end;
```

## Right

```pascal
type
  ELicenceError = class(Exception);

procedure CheckLicence(const AFileName: string);
begin
  if not FileExists(AFileName) then
    raise ELicenceError.Create('No licence file: ' + AFileName);
end;
```
