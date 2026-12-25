---
rule: collapsible-if
units: System.Classes
---

# collapsible-if

Two ifs, one question. One condition is shorter and takes away a level of indentation.

## Wrong

```pascal
procedure AddName(ANames: TStrings; const AName: string);
begin
  if AName <> '' then
    if ANames.IndexOf(AName) < 0 then
      ANames.Add(AName);
end;
```

## Right

```pascal
procedure AddName(ANames: TStrings; const AName: string);
begin
  if (AName <> '') and (ANames.IndexOf(AName) < 0) then
    ANames.Add(AName);
end;
```
