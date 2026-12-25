---
rule: override-changes-default-param
scope: project
---

# override-changes-default-param

The default comes from the declared type of the variable, not from the object. The same method then gets another value depending on how it is called.

## Wrong

```pascal
type
  TBase = class
  public
    procedure Print(ACopies: Integer = 1); virtual;
  end;
  TLabel = class(TBase)
  public
    procedure Print(ACopies: Integer = 2); override;
  end;

procedure TBase.Print(ACopies: Integer);
begin
  Writeln(ACopies);
end;

procedure TLabel.Print(ACopies: Integer);
begin
  Writeln('label ', ACopies);
end;
```

## Right

```pascal
type
  TBase = class
  public
    procedure Print(ACopies: Integer = 1); virtual;
  end;
  TLabel = class(TBase)
  public
    procedure Print(ACopies: Integer = 1); override;
  end;

procedure TBase.Print(ACopies: Integer);
begin
  Writeln(ACopies);
end;

procedure TLabel.Print(ACopies: Integer);
begin
  Writeln('label ', ACopies);
end;
```
