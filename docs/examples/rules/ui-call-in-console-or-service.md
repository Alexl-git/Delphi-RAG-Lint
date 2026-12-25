---
rule: ui-call-in-console-or-service
units: Vcl.Dialogs
scope: project
---

# ui-call-in-console-or-service

A console program or a service has nobody who answers a dialog. The program hangs at the message box.

## Wrong

```pascal
program ImportTool;

{$APPTYPE CONSOLE}

uses
  Vcl.Dialogs;

begin
  ShowMessage('Import finished');
end.
```

## Right

```pascal
program ImportTool;

{$APPTYPE CONSOLE}

begin
  Writeln('Import finished');
end.
```
