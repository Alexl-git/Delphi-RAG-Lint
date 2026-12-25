---
rule: boolean-assign-if
units: Vcl.StdCtrls
also: ifthen-to-if-expression
---

# boolean-assign-if

The condition is already the value. Four lines and two assignments say what one assignment says, and the branches can be exchanged by mistake.

## Wrong

```pascal
procedure ShowState(ADelete: TButton; ACount: Integer);
begin
  if ACount > 0 then
    ADelete.Enabled := True
  else
    ADelete.Enabled := False;
end;
```

## Right

```pascal
procedure ShowState(ADelete: TButton; ACount: Integer);
begin
  ADelete.Enabled := ACount > 0;
end;
```
