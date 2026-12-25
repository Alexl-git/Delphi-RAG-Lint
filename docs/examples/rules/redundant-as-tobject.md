---
rule: redundant-as-tobject
units: System.Generics.Collections
---

# redundant-as-tobject

Every class instance already is a TObject. The cast adds nothing and makes the reader look for a reason.

## Wrong

```pascal
procedure Remember(AList: TList<TObject>; AItem: TInterfacedObject);
begin
  AList.Add(AItem as TObject);
end;
```

## Right

```pascal
procedure Remember(AList: TList<TObject>; AItem: TInterfacedObject);
begin
  AList.Add(AItem);
end;
```

## Delphi 5

Delphi 5 has no TList<T>; use TList or TObjectList.
