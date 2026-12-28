---
rule: message-box-in-loop
units: System.SysUtils, System.Classes, Vcl.Dialogs
scope: project
---

# message-box-in-loop

With 300 names without a value the user closes 300 boxes, one after the other, and cannot stop it.

## Wrong

```pascal
procedure CheckNames(ANames: TStrings);
var
  I: Integer;
begin
  for I := 0 to ANames.Count - 1 do
    if ANames[I] = '' then
      ShowMessage('Line ' + IntToStr(I + 1) + ' has no name.');
end;
```

## Right

```pascal
procedure CheckNames(ANames: TStrings);
var
  I: Integer;
  LFaults: TStringList;
begin
  LFaults := TStringList.Create;
  try
    for I := 0 to ANames.Count - 1 do
      if ANames[I] = '' then
        LFaults.Add('Line ' + IntToStr(I + 1) + ' has no name.');
    if LFaults.Count > 0 then
      ShowMessage(LFaults.Text);
  finally
    LFaults.Free;
  end;
end;
```
