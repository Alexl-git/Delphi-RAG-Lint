---
rule: virtual-never-overridden
scope: project
---

# virtual-never-overridden

A virtual method that nothing overrides costs an indirect call and tells the reader to look for overrides.

## Wrong

```pascal
type
  TPrinter = class
  public
    procedure Print; virtual;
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
  public
    procedure Print;
  end;

procedure TPrinter.Print;
begin
  Writeln('page');
end;
```
