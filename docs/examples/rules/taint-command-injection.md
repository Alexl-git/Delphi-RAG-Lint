---
rule: taint-command-injection
units: Winapi.Windows, Winapi.ShellAPI, System.IOUtils
scope: project
also: unsafe-shellexecute
---

# taint-command-injection

The text comes from outside and becomes part of a command line. A caller who writes "x & del *.*" runs two commands. For a list of files no other program is needed.

## Wrong

```pascal
procedure ListFolder(const AFolder: string);
begin
  ShellExecute(0, 'open', 'cmd.exe', PChar('/c dir ' + AFolder), nil, SW_SHOWNORMAL);
end;

procedure ListFromCommandLine;
begin
  ListFolder(ParamStr(1));
end;
```

## Right

```pascal
procedure ListFolder(const AFolder: string);
begin
  for var FileName: string in TDirectory.GetFiles(AFolder) do
    Writeln(FileName);
end;

procedure ListFromCommandLine;
begin
  ListFolder(ParamStr(1));
end;
```

## Delphi 5

A variable declared inside the code came with Delphi 10.3. In older versions declare it in the var section of the routine.
