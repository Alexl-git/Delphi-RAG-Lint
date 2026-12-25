---
rule: method-order
---

# method-order

Bodies in another order than the declarations make every search a scroll through the unit.

## Wrong

```pascal
type
  TDoor = class
  public
    procedure Open;
    procedure Close;
  end;

procedure TDoor.Close;
begin
  Writeln('close');
end;

procedure TDoor.Open;
begin
  Writeln('open');
end;
```

## Right

```pascal
type
  TDoor = class
  public
    procedure Open;
    procedure Close;
  end;

procedure TDoor.Open;
begin
  Writeln('open');
end;

procedure TDoor.Close;
begin
  Writeln('close');
end;
```
