---
rule: di-registered-never-resolved
scope: project
no-compile: needs Spring4D
---

# di-registered-never-resolved

Nobody asks for this service any more. The registration keeps the class in the program and makes the reader believe that it is in use.

## Wrong

```pascal
unit Services;

interface

type
  IClock = interface
    ['{F1A2B3C4-D5E6-4F70-8A9B-1C2D3E4F5A01}']
    function Hour: Integer;
  end;

  TClock = class(TInterfacedObject, IClock)
  public
    function Hour: Integer;
  end;

  IFax = interface
    ['{F1A2B3C4-D5E6-4F70-8A9B-1C2D3E4F5A02}']
  end;

  TFax = class(TInterfacedObject, IFax)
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
  GlobalContainer.RegisterType<TFax>.Implements<IFax>;
  GlobalContainer.Build;
  Writeln(GlobalContainer.Resolve<IClock>.Hour);
end.
```

## Right

```pascal
unit Services;

interface

type
  IClock = interface
    ['{F1A2B3C4-D5E6-4F70-8A9B-1C2D3E4F5A01}']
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
