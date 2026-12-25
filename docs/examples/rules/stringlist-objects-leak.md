---
rule: stringlist-objects-leak
units: System.Classes
---

# stringlist-objects-leak

A TStringList does not free the objects stored in it unless OwnsObjects is set. Freeing the list leaves them all in memory.

## Wrong

```pascal
procedure BuildIndex(const ANames: array of string);
var
  List: TStringList;
  Name: string;
begin
  List := TStringList.Create;
  try
    for Name in ANames do
      List.AddObject(Name, TStringStream.Create(Name));
  finally
    List.Free;
  end;
end;
```

## Right

```pascal
procedure BuildIndex(const ANames: array of string);
var
  List: TStringList;
  Name: string;
begin
  List := TStringList.Create(True);
  try
    for Name in ANames do
      List.AddObject(Name, TStringStream.Create(Name));
  finally
    List.Free;
  end;
end;
```

## Delphi 5

`Create(OwnsObjects)` came with Delphi 2009; before that free each Objects[I] before the list.
