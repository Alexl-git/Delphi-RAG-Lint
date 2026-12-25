---
rule: classname-string-compare
units: Vcl.Controls, Vcl.StdCtrls
---

# classname-string-compare

The text matches only this very class. A descendant of TButton is not found, and neither is anything after the class was renamed; the compiler cannot help with a text.

## Wrong

```pascal
procedure DisableButton(AControl: TControl);
begin
  if AControl.ClassName = 'TButton' then
    AControl.Enabled := False;
end;
```

## Right

```pascal
procedure DisableButton(AControl: TControl);
begin
  if AControl is TButton then
    AControl.Enabled := False;
end;
```
