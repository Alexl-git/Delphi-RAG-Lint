---
rule: boolean-comparison-true
units: Vcl.Controls
---

# boolean-comparison-true

A Boolean is already a condition. The comparison adds nothing, and with a value from a C library, where True may be 1 or -1, it is even wrong.

## Wrong

```pascal
procedure HideIfShown(AControl: TControl);
begin
  if AControl.Visible = True then
    AControl.Hide;
end;
```

## Right

```pascal
procedure HideIfShown(AControl: TControl);
begin
  if AControl.Visible then
    AControl.Hide;
end;
```
