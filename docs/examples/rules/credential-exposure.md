---
rule: credential-exposure
scope: project
---

# credential-exposure

Log files are copied, mailed and kept for years. A password in them is known to everybody who ever looked for an error.

## Wrong

```pascal
procedure LogLine(const AText: string);
begin
  Writeln(ErrOutput, AText);
end;

procedure Login(const AUser, APassword: string);
begin
  LogLine('Login of ' + AUser + ' with ' + APassword);
end;
```

## Right

```pascal
procedure LogLine(const AText: string);
begin
  Writeln(ErrOutput, AText);
end;

procedure Login(const AUser, APassword: string);
begin
  LogLine('Login of ' + AUser);
  if APassword = '' then
    LogLine('The password is empty');
end;
```
