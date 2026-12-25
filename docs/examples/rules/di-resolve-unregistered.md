---
rule: di-resolve-unregistered
scope: project
no-compile: needs Spring4D
---

# di-resolve-unregistered

The registration was forgotten or deleted. The compiler has nothing to say about it, and the user gets the exception when he clicks the button.

## Wrong

```pascal
unit Services;

interface

type
  IClock = interface
    ['{A1B2C3D4-E5F6-4A7B-8C9D-0E1F2A3B4C01}']
  end;

  TClock = class(TInterfacedObject, IClock)
  end;

  ILog = interface
    ['{A1B2C3D4-E5F6-4A7B-8C9D-0E1F2A3B4C02}']
    procedure Write(const AText: string);
  end;

  TLog = class(TInterfacedObject, ILog)
  public
    procedure Write(const AText: string);
  end;

implementation

procedure TLog.Write(const AText: string);
begin
  Writeln(AText);
end;

end.
```

```pascal
program Shop;

uses
  Spring.Container,
  Services in 'Services.pas';

begin
  GlobalContainer.RegisterType<TClock>.Implements<IClock>;
  GlobalContainer.Build;
  GlobalContainer.Resolve<ILog>.Write('started');
end.
```

## Right

```pascal
unit Services;

interface

type
  IClock = interface
    ['{A1B2C3D4-E5F6-4A7B-8C9D-0E1F2A3B4C01}']
  end;

  TClock = class(TInterfacedObject, IClock)
  end;

  ILog = interface
    ['{A1B2C3D4-E5F6-4A7B-8C9D-0E1F2A3B4C02}']
    procedure Write(const AText: string);
  end;

  TLog = class(TInterfacedObject, ILog)
  public
    procedure Write(const AText: string);
  end;

implementation

procedure TLog.Write(const AText: string);
begin
  Writeln(AText);
end;

end.
```

```pascal
program Shop;

uses
  Spring.Container,
  Services in 'Services.pas';

begin
  GlobalContainer.RegisterType<TClock>.Implements<IClock>;
  GlobalContainer.RegisterType<TLog>.Implements<ILog>;
  GlobalContainer.Build;
  GlobalContainer.Resolve<ILog>.Write('started');
end.
```
