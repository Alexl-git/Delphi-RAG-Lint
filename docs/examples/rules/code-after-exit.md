---
rule: code-after-exit
units: System.Classes
---

# code-after-exit

Exit leaves at once, so the line below it never runs. The log stays empty, and nobody knows why.

## Wrong

```pascal
function FindName(ANames, ALog: TStrings; const AName: string): Boolean;
begin
  Result := ANames.IndexOf(AName) >= 0;
  if not Result then
  begin
    Exit;
    ALog.Add('Not found: ' + AName);
  end;
end;
```

## Right

```pascal
function FindName(ANames, ALog: TStrings; const AName: string): Boolean;
begin
  Result := ANames.IndexOf(AName) >= 0;
  if not Result then
    ALog.Add('Not found: ' + AName);
end;
```
