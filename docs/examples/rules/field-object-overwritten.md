---
rule: field-object-overwritten
units: System.SysUtils, System.Classes
scope: project
---

# field-object-overwritten

The constructor made a list already. Reload puts a new one in its place, and the old list can never be freed. Emptying the list is enough.

## Wrong

```pascal
type
  TCart = class
  strict private
    FItems: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Reload(const AFileName: string);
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

procedure TCart.Reload(const AFileName: string);
begin
  FItems := TStringList.Create;
  FItems.LoadFromFile(AFileName, TEncoding.UTF8);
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
    procedure Reload(const AFileName: string);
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

procedure TCart.Reload(const AFileName: string);
begin
  FItems.Clear;
  FItems.LoadFromFile(AFileName, TEncoding.UTF8);
end;
```

## Delphi 5

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows. `strict private` came with Delphi 2005. In older versions write `private`.
