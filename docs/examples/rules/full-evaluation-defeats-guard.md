---
rule: full-evaluation-defeats-guard
units: System.Classes
---

# full-evaluation-defeats-guard

With complete Boolean evaluation both sides run. The nil check no longer protects the access beside it.

## Wrong

```pascal
{$B+}
function HasItems(AList: TStrings): Boolean;
begin
  Result := (AList <> nil) and (AList.Count > 0);
end;
```

## Right

```pascal
{$B-}
function HasItems(AList: TStrings): Boolean;
begin
  Result := (AList <> nil) and (AList.Count > 0);
end;
```
