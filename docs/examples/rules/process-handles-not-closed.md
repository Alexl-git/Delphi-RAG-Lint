---
rule: process-handles-not-closed
units: Winapi.Windows, System.SysUtils
---

# process-handles-not-closed

CreateProcess gives back two handles, `hProcess` and `hThread`. Both stay open until they are closed, also when the started program has ended. A program that starts tools all day collects two for each start.

## Wrong

```pascal
procedure RunAndWait(const ACommand: string);
var
  Command: string;
  Info: TStartupInfo;
  Proc: TProcessInformation;
begin
  Command := ACommand;
  UniqueString(Command);
  FillChar(Info, SizeOf(Info), 0);
  Info.cb := SizeOf(Info);
  if CreateProcess(nil, PChar(Command), nil, nil, False, 0, nil, nil, Info, Proc) then
  begin
    WaitForSingleObject(Proc.hProcess, INFINITE);
    CloseHandle(Proc.hProcess);
  end;
end;
```

## Right

```pascal
procedure RunAndWait(const ACommand: string);
var
  Command: string;
  Info: TStartupInfo;
  Proc: TProcessInformation;
begin
  Command := ACommand;
  UniqueString(Command);
  FillChar(Info, SizeOf(Info), 0);
  Info.cb := SizeOf(Info);
  if CreateProcess(nil, PChar(Command), nil, nil, False, 0, nil, nil, Info, Proc) then
  begin
    CloseHandle(Proc.hThread);
    try
      WaitForSingleObject(Proc.hProcess, INFINITE);
    finally
      CloseHandle(Proc.hProcess);
    end;
  end;
end;
```
