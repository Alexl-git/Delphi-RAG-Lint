---
rule: index-before-bounds-check
---

# index-before-bounds-check

The element is read before the index is tested. At the end of the array the test comes too late.

## Wrong

```pascal
function IsZeroAt(const AValues: TArray<Integer>; AIndex: Integer): Boolean;
begin
  Result := (AValues[AIndex] = 0) and (AIndex < Length(AValues));
end;
```

## Right

```pascal
function IsZeroAt(const AValues: TArray<Integer>; AIndex: Integer): Boolean;
begin
  Result := (AIndex < Length(AValues)) and (AValues[AIndex] = 0);
end;
```

## Delphi 5

TArray came with Delphi 2009. In older versions declare the type: `type TValues = array of Integer`, with the element type that you need.
