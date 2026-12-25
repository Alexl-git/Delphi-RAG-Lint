---
rule: contract-unit-declares-class
---

# contract-unit-declares-class

Who uses the interface gets the class with it, creates it directly, and the two can never be exchanged. The class stays in a unit of its own.

## Wrong

```pascal
unit Shop.Contracts;

interface

type
  IPrinter = interface
    ['{E3C5D7F9-2B4A-4C6D-9E8F-0A1B2C3D4E01}']
    procedure Print(const AText: string);
  end;

  TPrinter = class(TInterfacedObject, IPrinter)
  public
    procedure Print(const AText: string);
  end;

implementation

procedure TPrinter.Print(const AText: string);
begin
  Writeln(AText);
end;

end.
```

## Right

```pascal
unit Shop.Contracts;

interface

type
  IPrinter = interface
    ['{E3C5D7F9-2B4A-4C6D-9E8F-0A1B2C3D4E01}']
    procedure Print(const AText: string);
  end;

implementation

end.
```

```pascal
unit Printers;

interface

uses
  Shop.Contracts;

type
  TPrinter = class(TInterfacedObject, IPrinter)
  public
    procedure Print(const AText: string);
  end;

implementation

procedure TPrinter.Print(const AText: string);
begin
  Writeln(AText);
end;

end.
```
