---
rule: com-string-ownership
units: Winapi.ActiveX
---

# com-string-ownership

Delphi frees a WideString itself. SysFreeString frees it a second time, and the program crashes later in another place.

## Wrong

```pascal
procedure PrintTitle(const ATitle: WideString);
var
  Title: WideString;
begin
  Title := ATitle + '!';
  Writeln(Title);
  SysFreeString(PWideChar(Title));
end;
```

## Right

```pascal
procedure PrintTitle(const ATitle: WideString);
var
  Title: WideString;
begin
  Title := ATitle + '!';
  Writeln(Title);
end;
```
