---
rule: component-default-mismatch
units: System.Classes
---

# component-default-mismatch

A value equal to the default is not written to the form file. The designer shows 10, nothing is saved, and the running program has the 5 of the constructor.

## Wrong

```pascal
type
  TPager = class(TComponent)
  strict private
    FRows: Integer;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property Rows: Integer read FRows write FRows default 10;
  end;

constructor TPager.Create(AOwner: TComponent);
begin
  inherited;
  FRows := 5;
end;
```

## Right

```pascal
type
  TPager = class(TComponent)
  strict private
    FRows: Integer;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property Rows: Integer read FRows write FRows default 10;
  end;

constructor TPager.Create(AOwner: TComponent);
begin
  inherited;
  FRows := 10;
end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
