---
rule: queue-nil-in-package
units: ToolsAPI, System.Classes
---

# queue-nil-in-package

A queued block without an owner cannot be removed when the package is unloaded. It then runs code that is no longer there.

## Wrong

```pascal
procedure Notify;
begin
  TThread.Queue(nil,
    procedure
    begin
      Writeln((BorlandIDEServices as IOTAServices).GetBaseRegistryKey);
    end);
end;
```

## Right

```pascal
procedure Notify;
begin
  TThread.Queue(TThread.Current,
    procedure
    begin
      Writeln((BorlandIDEServices as IOTAServices).GetBaseRegistryKey);
    end);
end;
```
