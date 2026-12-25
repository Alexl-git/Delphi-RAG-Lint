---
rule: inherited-order
units: System.Classes
---

# inherited-order

The base destructor runs first and takes apart what the members may still need. They are freed on a half destroyed object.

## Wrong

```pascal
type
  TModel = class(TComponent)
  private
    FItems: TStringList;
  public
    destructor Destroy; override;
  end;

destructor TModel.Destroy;
begin
  inherited;
  FItems.Free;
end;
```

## Right

```pascal
type
  TModel = class(TComponent)
  private
    FItems: TStringList;
  public
    destructor Destroy; override;
  end;

destructor TModel.Destroy;
begin
  FItems.Free;
  inherited;
end;
```
