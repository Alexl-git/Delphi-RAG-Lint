---
rule: createprocess-unquoted-path
units: Winapi.Windows
also: hardcoded-absolute-path, unsafe-shellexecute
---

# createprocess-unquoted-path

Without quotation marks Windows first looks for C:\Program.exe. Whoever puts a program there gets it started, with the rights of your user. Name the program in the first parameter, and put quotation marks around the path.

## Wrong

```pascal
procedure RunReport;
var
  Startup: TStartupInfo;
  Process: TProcessInformation;
  CommandLine: string;
begin
  Startup := Default(TStartupInfo);
  Startup.cb := SizeOf(Startup);
  CommandLine := 'C:\Program Files\Shop\report.exe /all';
  UniqueString(CommandLine);
  if CreateProcess(nil, PChar(CommandLine), nil, nil, False, 0, nil, nil, Startup, Process) then
  begin
    CloseHandle(Process.hThread);
    CloseHandle(Process.hProcess);
  end;
end;
```

## Right

```pascal
procedure RunReport(const AProgram: string);
var
  Startup: TStartupInfo;
  Process: TProcessInformation;
  CommandLine: string;
begin
  Startup := Default(TStartupInfo);
  Startup.cb := SizeOf(Startup);
  CommandLine := '"' + AProgram + '" /all';
  UniqueString(CommandLine);
  if CreateProcess(PChar(AProgram), PChar(CommandLine), nil, nil, False, 0, nil, nil, Startup, Process) then
  begin
    CloseHandle(Process.hThread);
    CloseHandle(Process.hProcess);
  end;
end;
```
