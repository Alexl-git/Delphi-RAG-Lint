---
rule: ctor-dtor-name
units: System.Classes
---

# ctor-dtor-name

Free calls Destroy and nothing else. A destructor with another name never runs, and the list leaks.

## Wrong

```pascal
type
  TNameCache = class
  strict private
    FNames: TStringList;
  public
    constructor Create;
    destructor Done;
  end;

constructor TNameCache.Create;
begin
  inherited;
  FNames := TStringList.Create;
end;

destructor TNameCache.Done;
begin
  FNames.Free;
  inherited Destroy;
end;
```

## Right

```pascal
type
  TNameCache = class
  strict private
    FNames: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
  end;

constructor TNameCache.Create;
begin
  inherited;
  FNames := TStringList.Create;
end;

destructor TNameCache.Destroy;
begin
  FNames.Free;
  inherited;
end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
