---
rule: repeated-type-switch
scope: project
---

# repeated-type-switch

The same case over the same type stands in several methods. A new kind has to be added in each, and one is easily forgotten.

## Wrong

```pascal
type
  TKind = (skCircle, skSquare);

  TShape = class
  private
    FKind: TKind;
  public
    constructor Create(AKind: TKind);
    function Name: string;
    function Corners: Integer;
    function Code: Char;
  end;

constructor TShape.Create(AKind: TKind);
begin
  FKind := AKind;
end;

function TShape.Name: string;
begin
  case FKind of
    skCircle: Result := 'circle';
    skSquare: Result := 'square';
  else
    Result := '';
  end;
end;

function TShape.Corners: Integer;
begin
  case FKind of
    skCircle: Result := 0;
    skSquare: Result := 4;
  else
    Result := -1;
  end;
end;

function TShape.Code: Char;
begin
  case FKind of
    skCircle: Result := 'C';
    skSquare: Result := 'S';
  else
    Result := '?';
  end;
end;
```

## Right

```pascal
type
  TShape = class
    function Name: string; virtual; abstract;
    function Corners: Integer; virtual; abstract;
  end;

  TCircle = class(TShape)
    function Name: string; override;
    function Corners: Integer; override;
  end;

function TCircle.Name: string;
begin
  Result := 'circle';
end;

function TCircle.Corners: Integer;
begin
  Result := 0;
end;
```
