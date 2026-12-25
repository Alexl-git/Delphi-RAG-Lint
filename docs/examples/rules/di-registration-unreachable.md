---
rule: di-registration-unreachable
scope: project
no-compile: needs Spring4D
---

# di-registration-unreachable

The registration stands in the source, so everybody believes that it is in force. Nobody calls the routine.

## Wrong

```pascal
unit Services;

interface

type
  IClock = interface
    ['{6E7F8A9B-1C2D-4E3F-8A4B-5C6D7E8F9A01}']
  end;

  TClock = class(TInterfacedObject, IClock)
  end;

  ILog = interface
    ['{6E7F8A9B-1C2D-4E3F-8A4B-5C6D7E8F9A02}']
  end;

  TLog = class(TInterfacedObject, ILog)
  end;

procedure RegisterClock;
procedure RegisterLog;

implementation

uses
  Spring.Container;

procedure RegisterClock;
begin
  GlobalContainer.RegisterType<TClock>.Implements<IClock>;
end;

procedure RegisterLog;
begin
  GlobalContainer.RegisterType<TLog>.Implements<ILog>;
end;

end.
```

```pascal
program Shop;

uses
  Spring.Container,
  Services in 'Services.pas';

begin
  RegisterClock;
  GlobalContainer.Build;
end.
```

## Right

```pascal
unit Services;

interface

type
  IClock = interface
    ['{6E7F8A9B-1C2D-4E3F-8A4B-5C6D7E8F9A01}']
  end;

  TClock = class(TInterfacedObject, IClock)
  end;

  ILog = interface
    ['{6E7F8A9B-1C2D-4E3F-8A4B-5C6D7E8F9A02}']
  end;

  TLog = class(TInterfacedObject, ILog)
  end;

procedure RegisterClock;
procedure RegisterLog;

implementation

uses
  Spring.Container;

procedure RegisterClock;
begin
  GlobalContainer.RegisterType<TClock>.Implements<IClock>;
end;

procedure RegisterLog;
begin
  GlobalContainer.RegisterType<TLog>.Implements<ILog>;
end;

end.
```

```pascal
program Shop;

uses
  Spring.Container,
  Services in 'Services.pas';

begin
  RegisterClock;
  RegisterLog;
  GlobalContainer.Build;
end.
```
