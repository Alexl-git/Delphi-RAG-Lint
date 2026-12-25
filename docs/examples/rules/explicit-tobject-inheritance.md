---
rule: explicit-tobject-inheritance
---

# explicit-tobject-inheritance

Every class descends from TObject. The word in brackets says nothing, and a reader looks twice whether there is a special ancestor.

## Wrong

```pascal
type
  TCounter = class(TObject)
  strict private
    FValue: Integer;
  public
    property Value: Integer read FValue write FValue;
  end;
```

## Right

```pascal
type
  TCounter = class
  strict private
    FValue: Integer;
  public
    property Value: Integer read FValue write FValue;
  end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
