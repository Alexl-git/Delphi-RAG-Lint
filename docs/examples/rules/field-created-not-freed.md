---
rule: field-created-not-freed
units: System.Classes
---

# field-created-not-freed

The object that creates a field owns it. Without a destructor that frees the field, every cart leaks its list.

## Wrong

```pascal
type
  TCart = class
  strict private
    FItems: TStringList;
  public
    constructor Create;
  end;

constructor TCart.Create;
begin
  inherited Create;
  FItems := TStringList.Create;
end;
```

## Right

```pascal
type
  TCart = class
  strict private
    FItems: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
  end;

constructor TCart.Create;
begin
  inherited Create;
  FItems := TStringList.Create;
end;

destructor TCart.Destroy;
begin
  FItems.Free;
  inherited;
end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
