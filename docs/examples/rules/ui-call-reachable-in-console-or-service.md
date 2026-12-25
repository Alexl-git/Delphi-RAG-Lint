---
rule: ui-call-reachable-in-console-or-service
scope: project
library: yes
also: heavy-initialization
---

# ui-call-reachable-in-console-or-service

The program runs at night from the task scheduler. The unit opens a message box when it starts, nobody is there to click on OK, and the program never ends.

## Wrong

```pascal Shop.Import.pas
unit Shop.Import;

interface

procedure ImportAll;

implementation

uses
  Vcl.Dialogs;

procedure CheckFolder;
begin
  if ParamCount = 0 then
    ShowMessage('No folder given');
end;

procedure ImportAll;
begin
  Writeln('Import finished');
end;

initialization
  CheckFolder;

end.
```

```pascal Import.dpr
program Import;

{$APPTYPE CONSOLE}

uses
  Shop.Import in 'Shop.Import.pas';

begin
  ImportAll;
end.
```

## Right

```pascal Shop.Import.pas
unit Shop.Import;

interface

procedure ImportAll;

implementation

procedure CheckFolder;
begin
  if ParamCount = 0 then
    Writeln(ErrOutput, 'No folder given');
end;

procedure ImportAll;
begin
  Writeln('Import finished');
end;

initialization
  CheckFolder;

end.
```

```pascal Import.dpr
program Import;

{$APPTYPE CONSOLE}

uses
  Shop.Import in 'Shop.Import.pas';

begin
  ImportAll;
end.
```
