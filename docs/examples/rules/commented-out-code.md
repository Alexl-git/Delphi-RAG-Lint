---
rule: commented-out-code
units: System.Classes
---

# commented-out-code

Nobody knows whether the line is still needed, wrong or a reminder, so nobody dares to delete it. The version control keeps the old text.

## Wrong

```pascal
procedure ResetList(ANames: TStrings);
begin
  ANames.Clear;
  // ANames.Add('default');
end;
```

## Right

```pascal
procedure ResetList(ANames: TStrings);
begin
  ANames.Clear;
end;
```
