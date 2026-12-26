---
rule: taint-log
units: Web.HTTPApp, Winapi.Windows, System.SysUtils, System.Classes
scope: project
---

# taint-log

A line break in the text makes a second log line, and that line can say anything.

## Wrong

```pascal
procedure LogLogin(ARequest: TWebRequest);
begin
  var Name: string := ARequest.QueryFields.Values['name'];
  OutputDebugString(PChar('login ' + Name));
end;
```

## Right

```pascal
procedure LogLogin(ARequest: TWebRequest);
begin
  var Name: string := ARequest.QueryFields.Values['name'];
  OutputDebugString(PChar('login ' + Name.Replace(#13, ' ').Replace(#10, ' ')));
end;
```

## Delphi 5

A variable declared inside the code came with Delphi 10.3. In older versions declare it in the var section of the routine.
