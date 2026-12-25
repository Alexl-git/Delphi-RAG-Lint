---
rule: di-captive-dependency
scope: project
no-compile: needs Spring4D
---

# di-captive-dependency

The cache lives as long as the program, and it keeps the first connection for ever. A connection that was meant to be new for every use is now shared, and after a network error it never comes back.

## Wrong

```pascal
unit Services;

interface

type
  IConnection = interface
    ['{0D9B9A41-7C0F-4B53-8B2C-1D8D9E6B5A01}']
  end;

  ICache = interface
    ['{0D9B9A41-7C0F-4B53-8B2C-1D8D9E6B5A02}']
  end;

  TConnection = class(TInterfacedObject, IConnection)
  end;

  TCache = class(TInterfacedObject, ICache)
  strict private
    FConnection: IConnection;
  public
    constructor Create(const AConnection: IConnection);
    property Connection: IConnection read FConnection;
  end;

implementation

constructor TCache.Create(const AConnection: IConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

end.
```

```pascal
program Shop;

uses
  Spring.Container,
  Services in 'Services.pas';

begin
  GlobalContainer.RegisterType<TConnection>.Implements<IConnection>;
  GlobalContainer.RegisterType<TCache>.Implements<ICache>.AsSingleton;
  GlobalContainer.Build;
end.
```

## Right

```pascal
unit Services;

interface

uses
  System.SysUtils;

type
  IConnection = interface
    ['{0D9B9A41-7C0F-4B53-8B2C-1D8D9E6B5A01}']
  end;

  ICache = interface
    ['{0D9B9A41-7C0F-4B53-8B2C-1D8D9E6B5A02}']
  end;

  TConnection = class(TInterfacedObject, IConnection)
  end;

  // asks for a new connection whenever it needs one
  TCache = class(TInterfacedObject, ICache)
  strict private
    FNewConnection: TFunc<IConnection>;
  public
    constructor Create(const ANewConnection: TFunc<IConnection>);
    property NewConnection: TFunc<IConnection> read FNewConnection;
  end;

implementation

constructor TCache.Create(const ANewConnection: TFunc<IConnection>);
begin
  inherited Create;
  FNewConnection := ANewConnection;
end;

end.
```

```pascal
program Shop;

uses
  Spring.Container,
  Services in 'Services.pas';

begin
  GlobalContainer.RegisterType<TConnection>.Implements<IConnection>;
  GlobalContainer.RegisterType<TCache>.Implements<ICache>.AsSingleton;
  GlobalContainer.Build;
end.
```
