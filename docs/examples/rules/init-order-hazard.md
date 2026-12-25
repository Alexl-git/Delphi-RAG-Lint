---
rule: init-order-hazard
scope: project
also: circular-uses, cycle-participant-unit
---

# init-order-hazard

The two units use each other, and the value is set by the one that starts later. The log reads an empty folder.

## Wrong

```pascal
program Demo;

uses
  Settings in 'Settings.pas',
  Log in 'Log.pas';

begin
  Touch;
end.
```

```pascal
unit Settings;

interface

function Folder: string;

implementation

uses
  Log;

var
  Path: string;

function Folder: string;
begin
  Touch;
  Result := Path;
end;

initialization
  Path := 'data';

end.
```

```pascal
unit Log;

interface

procedure Touch;

implementation

uses
  Settings;

procedure Touch;
begin
  Writeln('log');
end;

initialization
  Writeln(Folder);

end.
```

## Right

```pascal
program Demo;

uses
  Settings in 'Settings.pas',
  Log in 'Log.pas';

begin
  Touch;
end.
```

```pascal
unit Settings;

interface

function Folder: string;

implementation

var
  Path: string;

function Folder: string;
begin
  Result := Path;
end;

initialization
  Path := 'data';

end.
```

```pascal
unit Log;

interface

procedure Touch;

implementation

uses
  Settings;

procedure Touch;
begin
  Writeln('log');
end;

initialization
  Writeln(Folder);

end.
```
