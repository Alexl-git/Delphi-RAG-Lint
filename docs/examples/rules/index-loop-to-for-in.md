---
rule: index-loop-to-for-in
units: System.Classes
---

# index-loop-to-for-in

The index is only used to fetch the item. A for..in loop names the item itself and has no bounds that can be wrong.

## Wrong

```pascal
procedure PrintAll(ANames: TStrings);
var
  I: Integer;
begin
  for I := 0 to ANames.Count - 1 do
    Writeln(ANames[I]);
end;
```

## Right

```pascal
procedure PrintAll(ANames: TStrings);
var
  Name: string;
begin
  for Name in ANames do
    Writeln(Name);
end;
```

## Delphi 5

for..in needs Delphi 2005. In older versions the index loop is the right form.
