---
rule: writeln-in-source
units: System.SysUtils
---

# writeln-in-source

Writeln in application code is usually a debug line that was left in. A logger can be switched off and keeps the time.

## Wrong

```pascal
procedure Save(const AName: string);
begin
  WriteLn('saving ' + AName);
end;
```

## Right

```pascal
procedure Save(const AName: string; ALog: TProc<string>);
begin
  ALog('saving ' + AName);
end;
```

## Delphi 5

Anonymous methods came with Delphi 2009. In older versions pass a method: `type TWork = procedure of object`.
