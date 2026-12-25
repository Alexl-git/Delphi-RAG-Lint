---
rule: empty-finally
units: System.Classes
---

# empty-finally

The block promises a clean-up and does nothing. Here EndUpdate was forgotten, and the list stays frozen.

## Wrong

```pascal
procedure FillList(ATarget, ASource: TStrings);
begin
  ATarget.BeginUpdate;
  try
    ATarget.Assign(ASource);
  finally
  end;
end;
```

## Right

```pascal
procedure FillList(ATarget, ASource: TStrings);
begin
  ATarget.BeginUpdate;
  try
    ATarget.Assign(ASource);
  finally
    ATarget.EndUpdate;
  end;
end;
```
