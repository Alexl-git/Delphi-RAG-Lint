---
rule: outputdebugstring
---

# outputdebugstring

Debug output in a release reaches anyone who runs a debug viewer, and it costs time in a loop.

## Wrong

```pascal
unit Startup;

interface

procedure OpenSession;

implementation

uses
  Winapi.Windows;

procedure OpenSession;
begin
  OutputDebugString('session opened');
end;

end.
```

## Right

```pascal
unit Startup;

interface

procedure OpenSession;

implementation

uses
  Winapi.Windows;

procedure OpenSession;
begin
  {$IFDEF DEBUG}
  OutputDebugString('session opened');
  {$ENDIF}
end;

end.
```
