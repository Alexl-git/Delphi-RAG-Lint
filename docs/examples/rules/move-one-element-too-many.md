---
rule: move-one-element-too-many
---

# move-one-element-too-many

Behind the entry that goes away stand `Count - Index - 1` entries. Moving `Count - Index` of them reads one entry behind the last one. Mostly that is only garbage in a place that nobody looks at. When the array is full, the read goes past its memory, and that is an access violation once in a while.

## Wrong

```pascal
type
  TPriceList = class
  private
    FPrices: array of Currency;
    FCount: Integer;
  public
    procedure Delete(AIndex: Integer);
  end;

procedure TPriceList.Delete(AIndex: Integer);
begin
  Move(FPrices[AIndex + 1], FPrices[AIndex], (FCount - AIndex) * SizeOf(Currency));
  Dec(FCount);
end;
```

## Right

```pascal
type
  TPriceList = class
  private
    FPrices: array of Currency;
    FCount: Integer;
  public
    procedure Delete(AIndex: Integer);
  end;

procedure TPriceList.Delete(AIndex: Integer);
begin
  if AIndex < FCount - 1 then
    Move(FPrices[AIndex + 1], FPrices[AIndex], (FCount - AIndex - 1) * SizeOf(Currency));
  Dec(FCount);
end;
```
