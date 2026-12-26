---
rule: rtl-result-discarded
---

# rtl-result-discarded

Trim returns a new string and does not change the one it gets. The result is dropped, so the name still has its spaces.

## Wrong

```pascal
unit CustomerNames;

interface

function CleanName(const AName: string): string;

implementation

uses
  System.SysUtils;

function CleanName(const AName: string): string;
begin
  Result := AName.ToUpper;
  Trim(Result);
end;

end.
```

## Right

```pascal
unit CustomerNames;

interface

function CleanName(const AName: string): string;

implementation

uses
  System.SysUtils;

function CleanName(const AName: string): string;
begin
  Result := AName.ToUpper;
  Result := Trim(Result);
end;

end.
```
