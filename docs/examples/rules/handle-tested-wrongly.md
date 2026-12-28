---
rule: handle-tested-wrongly
units: Winapi.Windows
---

# handle-tested-wrongly

Windows has two ways to say that a handle function failed. CreateFile and FindFirstFile return INVALID_HANDLE_VALUE, which is -1. CreateMutex, CreateEvent, OpenProcess and LoadLibrary return 0. A test for the other value never sees the failure, and the program works on with a handle that is none. Off by default: 9 findings in 23 code bases, all of them right, too few for a figure.

## Wrong

```pascal
function CanRead(const AFile: string): Boolean;
var
  Handle: THandle;
begin
  Handle := CreateFile(PChar(AFile), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);
  Result := Handle <> 0;
  if Result then
    CloseHandle(Handle);
end;
```

## Right

```pascal
function CanRead(const AFile: string): Boolean;
var
  Handle: THandle;
begin
  Handle := CreateFile(PChar(AFile), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);
  Result := Handle <> INVALID_HANDLE_VALUE;
  if Result then
    CloseHandle(Handle);
end;
```
