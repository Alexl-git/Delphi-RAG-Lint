---
rule: missing-begin-update
units: System.SysUtils, Vcl.StdCtrls
---

# missing-begin-update

The list repaints after every item. With a few thousand items the window flickers and the loop takes many times longer.

## Wrong

```pascal
procedure Fill(AList: TListBox);
var
  I: Integer;
begin
  for I := 1 to 1000 do
    AList.Items.Add(IntToStr(I));
end;
```

## Right

```pascal
procedure Fill(AList: TListBox);
var
  I: Integer;
begin
  AList.Items.BeginUpdate;
  try
    for I := 1 to 1000 do
      AList.Items.Add(IntToStr(I));
  finally
    AList.Items.EndUpdate;
  end;
end;
```
