---
rule: unsafe-shellexecute
units: Winapi.ShellAPI, Winapi.Windows
---

# unsafe-shellexecute

A command line built from text lets crafted input add options or another program.

## Wrong

```pascal
procedure Compress(const AFolder: string);
begin
  WinExec(PAnsiChar(AnsiString('cmd /c zip -r out.zip ' + AFolder)), SW_HIDE);
end;
```

## Right

```pascal
procedure OpenFolder(const AFolder: string);
begin
  ShellExecute(0, 'open', PChar(AFolder), nil, nil, SW_SHOWNORMAL);
end;
```
