---
rule: index-check-admits-count
units: System.Classes, System.SysUtils
---

# index-check-admits-count

The entries of a list are numbered from 0 to `Count - 1`. A check with `> Count` looks right and stops every index but one: `Count` itself. The next line then fails with exactly this index, with an exception of the list, or for a dynamic array with whatever stands in memory behind it.

## Wrong

```pascal
function CustomerName(ANames: TStrings; AIndex: Integer): string;
begin
  if (AIndex < 0) or (AIndex > ANames.Count) then
    raise ERangeError.Create('No such customer');
  Result := ANames[AIndex];
end;
```

## Right

```pascal
function CustomerName(ANames: TStrings; AIndex: Integer): string;
begin
  if (AIndex < 0) or (AIndex >= ANames.Count) then
    raise ERangeError.Create('No such customer');
  Result := ANames[AIndex];
end;
```
