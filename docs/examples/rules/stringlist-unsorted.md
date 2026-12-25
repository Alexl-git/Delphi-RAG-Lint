---
rule: stringlist-unsorted
units: System.Classes
---

# stringlist-unsorted

Find searches by halving and expects a sorted list. In an unsorted list it misses entries that are there.

## Wrong

```pascal
function Contains(const AName: string): Boolean;
var
  Names: TStringList;
  Index: Integer;
begin
  Names := TStringList.Create;
  try
    Names.Add('Zoe');
    Names.Add('Adam');
    Result := Names.Find(AName, Index);
  finally
    Names.Free;
  end;
end;
```

## Right

```pascal
function Contains(const AName: string): Boolean;
var
  Names: TStringList;
  Index: Integer;
begin
  Names := TStringList.Create;
  try
    Names.Sorted := True;
    Names.Add('Zoe');
    Names.Add('Adam');
    Result := Names.Find(AName, Index);
  finally
    Names.Free;
  end;
end;
```
