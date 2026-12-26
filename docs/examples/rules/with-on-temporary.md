---
rule: with-on-temporary
scope: project
also: with-statement
---

# with-on-temporary

The object has no name apart from the with block, so nothing can free it and it leaks.

## Wrong

```pascal
type
  TPrinter = class
  private
    FCopies: Integer;
  public
    procedure Print;
    property Copies: Integer read FCopies write FCopies;
  end;

procedure TPrinter.Print;
begin
  Writeln(Copies);
end;

procedure PrintTwice;
begin
  with TPrinter.Create do
  begin
    Copies := 2;
    Print;
  end;
end;
```

## Right

```pascal
type
  TPrinter = class
  private
    FCopies: Integer;
  public
    procedure Print;
    property Copies: Integer read FCopies write FCopies;
  end;

procedure TPrinter.Print;
begin
  Writeln(Copies);
end;

procedure PrintTwice;
var
  Printer: TPrinter;
begin
  Printer := TPrinter.Create;
  try
    Printer.Copies := 2;
    Printer.Print;
  finally
    Printer.Free;
  end;
end;
```
