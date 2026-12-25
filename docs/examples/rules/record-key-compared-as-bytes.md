---
rule: record-key-compared-as-bytes
units: System.SysUtils, System.Generics.Collections, System.Generics.Defaults, System.Hash
---

# record-key-compared-as-bytes

Without a comparer the dictionary compares a record key byte by byte. Two equal strings at different addresses are then different keys, and the lookup misses.

## Wrong

```pascal
type
  TPartKey = record
    Code: string;
    Revision: Integer;
  end;

function NewStock: TDictionary<TPartKey, Integer>;
begin
  Result := TDictionary<TPartKey, Integer>.Create;
end;
```

## Right

```pascal
type
  TPartKey = record
    Code: string;
    Revision: Integer;
  end;

function NewStock: TDictionary<TPartKey, Integer>;
begin
  Result := TDictionary<TPartKey, Integer>.Create(TEqualityComparer<TPartKey>.Construct(
    function(const ALeft, ARight: TPartKey): Boolean
    begin
      Result := (ALeft.Code = ARight.Code) and (ALeft.Revision = ARight.Revision);
    end,
    function(const AKey: TPartKey): Integer
    begin
      Result := THashBobJenkins.GetHashValue(AKey.Code) xor AKey.Revision;
    end));
end;
```

## Delphi 5

Delphi 5 has no generic collections. Keep the keys as text in a sorted TStringList, for example Code + '|' + IntToStr(Revision).
