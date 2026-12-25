---
rule: out-param-not-set
units: System.SysUtils
---

# out-param-not-set

An out parameter promises the caller a value. When the text is empty, the caller goes on with whatever its variable held.

## Wrong

```pascal
procedure ReadPort(const AText: string; out APort: Integer);
begin
  if AText <> '' then
    APort := StrToInt(AText);
end;
```

## Right

```pascal
const
  DefaultPort = 8080;

procedure ReadPort(const AText: string; out APort: Integer);
begin
  APort := DefaultPort;
  if AText <> '' then
    APort := StrToInt(AText);
end;
```
