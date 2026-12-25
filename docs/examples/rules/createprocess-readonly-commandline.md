---
rule: createprocess-readonly-commandline
units: Winapi.Windows
---

# createprocess-readonly-commandline

CreateProcessW writes into the command line. A constant lies in memory that may not be written, so the call can stop with an access violation, though only on some machines.

## Wrong

```pascal
const
  ReportOptions = 'report /all';

procedure RunReport(const AProgram: string);
var
  Startup: TStartupInfo;
  Process: TProcessInformation;
begin
  Startup := Default(TStartupInfo);
  Startup.cb := SizeOf(Startup);
  if CreateProcess(PChar(AProgram), PChar(ReportOptions), nil, nil, False, 0, nil, nil, Startup, Process) then
  begin
    CloseHandle(Process.hThread);
    CloseHandle(Process.hProcess);
  end;
end;
```

## Right

```pascal
const
  ReportOptions = 'report /all';

procedure RunReport(const AProgram: string);
var
  Startup: TStartupInfo;
  Process: TProcessInformation;
  CommandLine: string;
begin
  Startup := Default(TStartupInfo);
  Startup.cb := SizeOf(Startup);
  CommandLine := ReportOptions;
  UniqueString(CommandLine);
  if CreateProcess(PChar(AProgram), PChar(CommandLine), nil, nil, False, 0, nil, nil, Startup, Process) then
  begin
    CloseHandle(Process.hThread);
    CloseHandle(Process.hProcess);
  end;
end;
```

## Delphi 5

Delphi 5 calls the ANSI version, which copies the text. Write the variable anyway: the code then survives the update.
