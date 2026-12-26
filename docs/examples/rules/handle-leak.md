---
rule: handle-leak
units: System.SysUtils, Winapi.Windows
---

# handle-leak

Windows keeps the file open until the handle is closed or the program ends. Other programs cannot delete it, and a server runs out of handles.

## Wrong

```pascal
function FileSizeOf(const AFileName: string): Int64;
var
  Handle: THandle;
begin
  Handle := CreateFile(PChar(AFileName), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);
  if Handle = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
  if not GetFileSizeEx(Handle, Result) then
    RaiseLastOSError;
end;
```

## Right

```pascal
function FileSizeOf(const AFileName: string): Int64;
var
  Handle: THandle;
begin
  Handle := CreateFile(PChar(AFileName), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);
  if Handle = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
  try
      if not GetFileSizeEx(Handle, Result) then
      RaiseLastOSError;
  finally
    CloseHandle(Handle);
  end;
end;
```

## Delphi 5

RaiseLastOSError came with Delphi 6. In Delphi 5 the routine is RaiseLastWin32Error.
