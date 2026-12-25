---
rule: heavy-initialization
units: System.IOUtils
scope: project
---

# heavy-initialization

Initialization runs before the program has a window or a handler. A failure there ends the start without a readable message.

## Wrong

```pascal
unit LogSetup;

interface

implementation

uses
  System.IOUtils;

initialization
  TDirectory.CreateDirectory('logs');
end.
```

## Right

```pascal
unit LogSetup;

interface

procedure PrepareLog;

implementation

uses
  System.IOUtils;

procedure PrepareLog;
begin
  TDirectory.CreateDirectory('logs');
end;

end.
```
