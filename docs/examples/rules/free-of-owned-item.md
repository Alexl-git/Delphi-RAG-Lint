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
