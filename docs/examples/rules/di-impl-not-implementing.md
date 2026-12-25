---
rule: di-impl-not-implementing
scope: project
no-compile: needs Spring4D
---

# di-impl-not-implementing

The compiler cannot check this line, because both types are only parameters. The program compiles and stops at the start, when the container is built.

## Wrong

```pascal
unit Printers;

interface

type
  IPrinter = interface
    ['{7D1D0C3E-59E1-4E1C-8F0E-0E5A3C1B7701}']
  end;

  TPdfPrinter = class(TInterfacedObject)
  end;

implementation

end.
```

```pascal
program Shop;

uses
  Spring.Container,
  Printers in 'Printers.pas';

begin
  GlobalContainer.RegisterType<TPdfPrinter>.Implements<IPrinter>;
  GlobalContainer.Build;
end.
```

## Right

```pascal
unit Printers;

interface

type
  IPrinter = interface
    ['{7D1D0C3E-59E1-4E1C-8F0E-0E5A3C1B7701}']
  end;

  TPdfPrinter = class(TInterfacedObject, IPrinter)
  end;

implementation

end.
```

```pascal
program Shop;

uses
  Spring.Container,
  Printers in 'Printers.pas';

begin
  GlobalContainer.RegisterType<TPdfPrinter>.Implements<IPrinter>;
  GlobalContainer.Build;
end.
```
