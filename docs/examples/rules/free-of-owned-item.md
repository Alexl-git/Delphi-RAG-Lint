---
rule: free-of-owned-item
units: System.Classes, System.Generics.Collections
---

# free-of-owned-item

A TObjectList that owns its items frees them itself. Freed by hand as well, the item is destroyed twice. Delete removes the item and frees it.

## Wrong

```pascal
procedure DropFirst(const ANames: array of string);
var
  Pages: TObjectList<TStringList>;
  Page: TStringList;
  Name: string;
begin
  Pages := TObjectList<TStringList>.Create(True);
  try
    for Name in ANames do
      Pages.Add(TStringList.Create);
    Page := Pages[0];
    Page.Free;
    Writeln(Pages.Count);
  finally
    Pages.Free;
  end;
end;
```

## Right

```pascal
procedure DropFirst(const ANames: array of string);
var
  Pages: TObjectList<TStringList>;
  Name: string;
begin
  Pages := TObjectList<TStringList>.Create(True);
  try
    for Name in ANames do
      Pages.Add(TStringList.Create);
    Pages.Delete(0);
    Writeln(Pages.Count);
  finally
    Pages.Free;
  end;
end;
```

## Delphi 5

The loop `for .. in` came with Delphi 2005. In older versions count: `for I := 0 to Count - 1`, or `for I := Low(Values) to High(Values)` for an array. The generic lists came with Delphi 2009. In older versions use TObjectList of the unit Contnrs or TList of the unit Classes, with a type cast on reading.
