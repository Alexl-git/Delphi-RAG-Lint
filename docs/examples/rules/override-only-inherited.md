---
rule: override-only-inherited
---

# override-only-inherited

The override changes nothing. It has to be read, kept in step with the base class and stepped through while debugging.

## Wrong

```pascal
type
  TBase = class
  public
    procedure Save; virtual;
  end;
  TOrder = class(TBase)
  public
    procedure Save; override;
  end;

procedure TBase.Save;
begin
  Writeln('saved');
end;

procedure TOrder.Save;
begin
  inherited;
end;
```

## Right

```pascal
type
  TBase = class
  public
    procedure Save; virtual;
  end;
  TOrder = class(TBase)
  end;

procedure TBase.Save;
begin
  Writeln('saved');
end;
```
