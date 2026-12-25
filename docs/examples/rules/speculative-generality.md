---
rule: speculative-generality
scope: project
---

# speculative-generality

An interface with one implementor adds a layer to read through without a second choice behind it.

## Wrong

```pascal
type
  IPrinter = interface
    ['{5C1D8B9E-3A47-4F2D-9B60-7E8A1C4D2F53}']
    procedure Print;
  end;

  TPrinter = class(TInterfacedObject, IPrinter)
    procedure Print;
  end;

procedure TPrinter.Print;
begin
  Writeln('page');
end;
```

## Right

```pascal
type
  TPrinter = class
    procedure Print;
  end;

procedure TPrinter.Print;
begin
  Writeln('page');
end;
```
