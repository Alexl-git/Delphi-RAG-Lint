---
rule: cast-before-free
units: System.Classes
---

# cast-before-free

Free is there for every object. The cast adds nothing, and with "as" a wrong type raises an exception before anything is freed.

## Wrong

```pascal
type
  TOwner = class
  strict private
    FSource: TObject;
  public
    constructor Create(ASource: TObject);
    destructor Destroy; override;
  end;

constructor TOwner.Create(ASource: TObject);
begin
  inherited Create;
  FSource := ASource;
end;

destructor TOwner.Destroy;
begin
  (FSource as TStream).Free;
  inherited;
end;
```

## Right

```pascal
type
  TOwner = class
  strict private
    FSource: TObject;
  public
    constructor Create(ASource: TObject);
    destructor Destroy; override;
  end;

constructor TOwner.Create(ASource: TObject);
begin
  inherited Create;
  FSource := ASource;
end;

destructor TOwner.Destroy;
begin
  FSource.Free;
  inherited;
end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
