---
rule: same-call-twice-in-a-row
units: System.SysUtils, System.Classes
---

# same-call-twice-in-a-row

One line was copied and not changed. The second list keeps its old content, and the first one is loaded twice.

## Wrong

```pascal
procedure LoadLists(ANames, ACities: TStringList);
begin
  ANames.LoadFromFile('names.txt', TEncoding.UTF8);
  ANames.LoadFromFile('names.txt', TEncoding.UTF8);
  ACities.Sort;
end;
```

## Right

```pascal
procedure LoadLists(ANames, ACities: TStringList);
begin
  ANames.LoadFromFile('names.txt', TEncoding.UTF8);
  ACities.LoadFromFile('cities.txt', TEncoding.UTF8);
  ACities.Sort;
end;
```
