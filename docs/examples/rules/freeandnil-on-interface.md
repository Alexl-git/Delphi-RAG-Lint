---
rule: freeandnil-on-interface
units: System.SysUtils
wrong-no-compile: since Delphi 10.4 FreeAndNil takes objects only, so the compiler refuses the line; older versions accept it and crash
---

# freeandnil-on-interface

An interface is counted, not freed by hand. FreeAndNil treats the reference as an object and destroys memory at the wrong address. Assign nil to let go of it.

## Wrong

```pascal
type
  TDocument = class
  strict private
    FPrinter: IInterface;
  public
    procedure Close;
  end;

procedure TDocument.Close;
begin
  FreeAndNil(FPrinter);
end;
```

## Right

```pascal
type
  TDocument = class
  strict private
    FPrinter: IInterface;
  public
    procedure Close;
  end;

procedure TDocument.Close;
begin
  FPrinter := nil;
end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
