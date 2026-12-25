---
rule: disallowed-method
units: Winapi.Windows
config: {"disallowed": {"methods": [{"name": "Sleep", "reason": "use an event with a timeout"}]}}
---

# disallowed-method

A rule of the team belongs into the configuration, not into a document. Here the team does not want Sleep, because nobody can wake the program up; an event can be signalled.

## Wrong

```pascal
procedure WaitForPrinter;
const
  OneSecond = 1000;
begin
  Sleep(OneSecond);
end;
```

## Right

```pascal
procedure WaitForPrinter(AReady: THandle);
const
  OneSecond = 1000;
begin
  if WaitForSingleObject(AReady, OneSecond) <> WAIT_OBJECT_0 then
    Writeln('The printer is not ready');
end;
```
