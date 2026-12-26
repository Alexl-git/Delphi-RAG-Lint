---
rule: ignored-must-use-result
units: System.SysUtils
---

# ignored-must-use-result

DeleteFile reports failure only through its result. Ignored, the program goes on as if the old file were gone.

## Wrong

```pascal
procedure RemoveOldLog(const AFileName: string);
begin
  DeleteFile(AFileName);
end;
```

## Right

```pascal
procedure RemoveOldLog(const AFileName: string);
begin
  if not DeleteFile(AFileName) then
    RaiseLastOSError;
end;
```

## Delphi 5

RaiseLastOSError came with Delphi 6. In Delphi 5 the routine is RaiseLastWin32Error.
