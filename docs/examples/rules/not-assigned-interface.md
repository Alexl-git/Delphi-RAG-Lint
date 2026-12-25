---
rule: not-assigned-interface
---

# not-assigned-interface

A local interface variable starts as nil. A call through it is an access violation, every time.

## Wrong

```pascal
type
  IGreeter = interface
    ['{6C0E1B0C-9B0F-4C39-8C1D-5B1F3B0B7A11}']
    procedure Greet(const AName: string);
  end;

procedure Welcome;
var
  AGreeter: IGreeter;
begin
  AGreeter.Greet('Anna');
end;
```

## Right

```pascal
type
  IGreeter = interface
    ['{6C0E1B0C-9B0F-4C39-8C1D-5B1F3B0B7A11}']
    procedure Greet(const AName: string);
  end;

procedure Welcome(const AGreeter: IGreeter);
begin
  AGreeter.Greet('Anna');
end;
```
