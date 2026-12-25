---
rule: parameter-type-too-wide
scope: project
---

# parameter-type-too-wide

The routine asks for more than it uses. Callers with another kind of list cannot use it.

## Wrong

```pascal
type
  TStore = class
  private
    FCount: Integer;
  public
    constructor Create(ACount: Integer);
    property Count: Integer read FCount;
  end;
  TNamedStore = class(TStore)
  private
    FName: string;
  public
    property Name: string read FName write FName;
  end;

constructor TStore.Create(ACount: Integer);
begin
  inherited Create;
  FCount := ACount;
end;

function Size(AStore: TNamedStore): Integer;
begin
  Result := AStore.Count;
end;
```

## Right

```pascal
type
  TStore = class
  private
    FCount: Integer;
  public
    constructor Create(ACount: Integer);
    property Count: Integer read FCount;
  end;

constructor TStore.Create(ACount: Integer);
begin
  inherited Create;
  FCount := ACount;
end;

function Size(AStore: TStore): Integer;
begin
  Result := AStore.Count;
end;
```
