---
rule: di-resolve-in-loop
units: System.Classes, Spring.Container
no-compile: needs Spring4D
---

# di-resolve-in-loop

The answer is the same in every round, but the container searches each time; for a transient service it even makes a new object per line.

## Wrong

```pascal
type
  ILog = interface
    ['{1F2E3D4C-5B6A-4798-8A9B-0C1D2E3F4A01}']
    procedure Write(const AText: string);
  end;

procedure LogAll(ALines: TStrings);
var
  Line: string;
begin
  for Line in ALines do
    GlobalContainer.Resolve<ILog>.Write(Line);
end;
```

## Right

```pascal
type
  ILog = interface
    ['{1F2E3D4C-5B6A-4798-8A9B-0C1D2E3F4A01}']
    procedure Write(const AText: string);
  end;

procedure LogAll(ALines: TStrings);
var
  Line: string;
  Log: ILog;
begin
  Log := GlobalContainer.Resolve<ILog>;
  for Line in ALines do
    Log.Write(Line);
end;
```
