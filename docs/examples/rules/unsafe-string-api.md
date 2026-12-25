---
rule: unsafe-string-api
units: System.SysUtils
---

# unsafe-string-api

StrCopy does not know how long the target is and writes past its end when the source is longer.

## Wrong

```pascal
procedure FillName(ATarget: PChar; const AName: string);
begin
  StrCopy(ATarget, PChar(AName));
end;
```

## Right

```pascal
procedure FillName(ATarget: PChar; ASize: Integer; const AName: string);
begin
  StrLCopy(ATarget, PChar(AName), ASize - 1);
end;
```
