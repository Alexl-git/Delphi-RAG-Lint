---
rule: compiler-magic-comments
units: System.Classes
---

# compiler-magic-comments

A TODO in the code is seen by whoever happens to open the unit. Do it now, or write it where the team plans its work.

## Wrong

```pascal
procedure AddName(ANames: TStrings; const AName: string);
begin
  // TODO: skip empty names
  ANames.Add(AName);
end;
```

## Right

```pascal
procedure AddName(ANames: TStrings; const AName: string);
begin
  if AName <> '' then
    ANames.Add(AName);
end;
```
