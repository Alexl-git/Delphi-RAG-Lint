---
rule: container-items-leak
units: System.Generics.Collections
---

# container-items-leak

A plain list holds references only. Freeing the list does not free the objects in it, so all of them leak. TObjectList owns its items and frees them.

## Wrong

```pascal
type
  TPage = class
  end;

procedure ShowPages;
var
  Pages: TList<TPage>;
begin
  Pages := TList<TPage>.Create;
  try
    Pages.Add(TPage.Create);
    Pages.Add(TPage.Create);
    Writeln(Pages.Count);
  finally
    Pages.Free;
  end;
end;
```

## Right

```pascal
type
  TPage = class
  end;

procedure ShowPages;
var
  Pages: TObjectList<TPage>;
begin
  Pages := TObjectList<TPage>.Create(True);
  try
    Pages.Add(TPage.Create);
    Pages.Add(TPage.Create);
    Writeln(Pages.Count);
  finally
    Pages.Free;
  end;
end;
```

## Delphi 5

Use TObjectList of the unit Contnrs; it owns its items too.
