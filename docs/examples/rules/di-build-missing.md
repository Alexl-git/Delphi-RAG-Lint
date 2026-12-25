---
rule: di-build-missing
scope: project
no-compile: needs Spring4D
---

# di-build-missing

Without Build the container knows the types but never connects them. The first Resolve raises an exception, often only on the way the tests do not take.

## Wrong

```pascal
unit Services;

interface

type
  IClock = interface
    ['{5B0E7A52-6B6C-4E4C-9A53-0B9B6C0C7F10}']
    function Hour: Integer;
  end;

  TClock = class(TInterfacedObject, IClock)
  public
    function Hour: Integer;
  end;

implementation

function TClock.Hour: Integer;
begin
  Result := 9;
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
  Writeln(GlobalContainer.Resolve<IClock>.Hour);
end.
```

## Right

```pascal
unit Services;

interface

type
  IClock = interface
    ['{5B0E7A52-6B6C-4E4C-9A53-0B9B6C0C7F10}']
    function Hour: Integer;
  end;

  TClock = class(TInterfacedObject, IClock)
  public
    function Hour: Integer;
  end;

implementation

function TClock.Hour: Integer;
begin
  Result := 9;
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
  Writeln(GlobalContainer.Resolve<IClock>.Hour);
end.
```
