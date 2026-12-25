---
rule: process-bare-exe-name
units: Winapi.Windows, Winapi.ShellAPI, System.SysUtils
---

# process-bare-exe-name

Windows searches the current folder and the PATH for a bare name. A file of that name placed there runs instead of the intended program.

## Wrong

```pascal
procedure OpenEditor;
begin
  ShellExecute(0, 'open', 'notepad.exe', nil, nil, SW_SHOWNORMAL);
end;
```

## Right

```pascal
procedure OpenEditor;
begin
  ShellExecute(0, 'open', PChar(GetEnvironmentVariable('windir') + '\notepad.exe'), nil, nil, SW_SHOWNORMAL);
end;
```
