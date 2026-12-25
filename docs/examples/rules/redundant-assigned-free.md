---
rule: redundant-assigned-free
units: System.Classes
---

# redundant-assigned-free

Free tests for nil itself. The extra test says nothing and makes the reader look for a reason.

## Wrong

```pascal
type
  TCart = class
  strict private
    FItems: TStringList;
  public
    destructor Destroy; override;
  end;

destructor TCart.Destroy;
begin
  if Assigned(FItems) then
    FItems.Free;
  inherited;
end;
```

## Right

```pascal
type
  TCart = class
  strict private
    FItems: TStringList;
  public
    destructor Destroy; override;
  end;

destructor TCart.Destroy;
begin
  FItems.Free;
  inherited;
end;
```
