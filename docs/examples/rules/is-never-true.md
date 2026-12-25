---
rule: is-never-true
units: System.SysUtils
scope: project
wrong-no-compile: the compiler reports E2015 for this case
---

# is-never-true

The two classes are unrelated, so no object is both. The branch behind the test never runs.

## Wrong

```pascal
type
  IPrintable = interface
    ['{7D2A9C41-3E58-4B0A-9F16-8C5D1E2B4A70}']
    procedure Print;
  end;
  TInvoice = class sealed
  end;

function CanPrint(AInvoice: TInvoice): Boolean;
begin
  Result := AInvoice is IPrintable;
end;
```

## Right

```pascal
type
  IPrintable = interface
    ['{7D2A9C41-3E58-4B0A-9F16-8C5D1E2B4A70}']
    procedure Print;
  end;
  TInvoice = class sealed(TInterfacedObject, IPrintable)
    procedure Print;
  end;

procedure TInvoice.Print;
begin
  Writeln('invoice');
end;

function CanPrint(AInvoice: TObject): Boolean;
begin
  Result := Supports(AInvoice, IPrintable);
end;
```
