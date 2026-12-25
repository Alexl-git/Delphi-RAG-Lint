---
rule: mutable-dictionary-key
units: System.Generics.Collections
scope: project
---

# mutable-dictionary-key

The hash is computed when the key is added. After a change of the field the entry can no longer be found.

## Wrong

```pascal
type
  TKey = class
  private
    FCode: Integer;
  public
    constructor Create(ACode: Integer);
    function Equals(AObject: TObject): Boolean; override;
    function GetHashCode: Integer; override;
    property Code: Integer read FCode write FCode;
  end;

constructor TKey.Create(ACode: Integer);
begin
  inherited Create;
  FCode := ACode;
end;

function TKey.Equals(AObject: TObject): Boolean;
begin
  Result := (AObject is TKey) and (TKey(AObject).FCode = FCode);
end;

function TKey.GetHashCode: Integer;
begin
  Result := FCode;
end;

function NewMap: TDictionary<TKey, string>;
begin
  Result := TDictionary<TKey, string>.Create;
end;
```

## Right

```pascal
type
  TKey = class
  private
    FCode: Integer;
  public
    constructor Create(ACode: Integer);
    function Equals(AObject: TObject): Boolean; override;
    function GetHashCode: Integer; override;
    property Code: Integer read FCode;
  end;

constructor TKey.Create(ACode: Integer);
begin
  inherited Create;
  FCode := ACode;
end;

function TKey.Equals(AObject: TObject): Boolean;
begin
  Result := (AObject is TKey) and (TKey(AObject).FCode = FCode);
end;

function TKey.GetHashCode: Integer;
begin
  Result := FCode;
end;

function NewMap: TDictionary<TKey, string>;
begin
  Result := TDictionary<TKey, string>.Create;
end;
```
