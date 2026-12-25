---
rule: getlasterror-after-other-call
units: Winapi.Windows, System.SysUtils
---

# getlasterror-after-other-call

Every API call may replace the last error code. After CloseHandle the message reports the wrong error, often "completed successfully".

## Wrong

```pascal
procedure ReadHeader(const AFileName: string; var ABuffer: array of Byte);
var
  H: THandle;
  Count: DWORD;
begin
  H := CreateFile(PChar(AFileName), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);
  if H = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
  if not ReadFile(H, ABuffer[0], Length(ABuffer), Count, nil) then
  begin
    CloseHandle(H);
    RaiseLastOSError;
  end;
  CloseHandle(H);
end;
```

## Right

```pascal
procedure ReadHeader(const AFileName: string; var ABuffer: array of Byte);
var
  H: THandle;
  Count: DWORD;
begin
  H := CreateFile(PChar(AFileName), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);
  if H = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
  try
    if not ReadFile(H, ABuffer[0], Length(ABuffer), Count, nil) then
      RaiseLastOSError;
  finally
    CloseHandle(H);
  end;
end;
```
