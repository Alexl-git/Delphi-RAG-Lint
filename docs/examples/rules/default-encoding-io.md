---
rule: default-encoding-io
units: System.SysUtils, System.Classes
---

# default-encoding-io

Without a second parameter the text is written in the code page of this Windows. On a computer in another country every special letter comes out wrong.

## Wrong

```pascal
procedure SaveNames(ANames: TStrings; const AFileName: string);
begin
  ANames.SaveToFile(AFileName);
end;
```

## Right

```pascal
procedure SaveNames(ANames: TStrings; const AFileName: string);
begin
  ANames.SaveToFile(AFileName, TEncoding.UTF8);
end;
```

## Delphi 5

SaveToFile has no second parameter and always writes the code page of Windows. `UTF8Encode` came with Delphi 6.
