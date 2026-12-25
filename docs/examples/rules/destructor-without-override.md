---
rule: destructor-without-override
units: System.Classes
---

# destructor-without-override

Free calls the virtual destructor of TObject. A Destroy without override is a new method that nobody calls, so the list is never freed.

## Wrong

```pascal
type
  TCart = class
  strict private
    FItems: TStringList;
  public
    constructor Create;
    destructor Destroy;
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
