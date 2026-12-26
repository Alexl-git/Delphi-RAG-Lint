---
rule: disallowed-type
units: System.Generics.Collections, System.Contnrs
config: {"disallowed": {"types": [{"name": "TObjectList", "reason": "use TObjectList<T>, it knows its type"}]}}
---

# disallowed-type

A rule of the team belongs into the configuration, not into a document. Here the team does not want the old TObjectList, because every read needs a cast; the generic list knows what it holds.

## Wrong

```pascal
function CountOf(AItems: System.Contnrs.TObjectList): Integer;
begin
  Result := AItems.Count;
end;
```

## Right

```pascal
function CountOf(AItems: TList<TObject>): Integer;
begin
  Result := AItems.Count;
end;
```

## Delphi 5

The generic lists came with Delphi 2009. In older versions use TObjectList of the unit Contnrs or TList of the unit Classes, with a type cast on reading.
