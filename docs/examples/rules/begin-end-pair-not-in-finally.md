---
rule: begin-end-pair-not-in-finally
units: System.Classes
---

# begin-end-pair-not-in-finally

When something between the two calls raises, EndUpdate is never called. The list on the screen stays frozen until the program is restarted.

## Wrong

```pascal
procedure FillNumbers(ATarget: TStrings; ASource: TStrings);
begin
  ATarget.BeginUpdate;
  ATarget.Clear;
  ATarget.AddStrings(ASource);
  ATarget.EndUpdate;
end;
```

## Right

```pascal
procedure FillNumbers(ATarget: TStrings; ASource: TStrings);
begin
  ATarget.BeginUpdate;
  try
    ATarget.Clear;
    ATarget.AddStrings(ASource);
  finally
    ATarget.EndUpdate;
  end;
end;
```
