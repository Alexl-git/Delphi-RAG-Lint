---
rule: constant-return
scope: project
---

# constant-return

Both ways give the same answer. One of them should say no; the caller believes that the empty order was saved.

## Wrong

```pascal
function SaveOrder(ALineCount: Integer): Boolean;
begin
  if ALineCount = 0 then
    Exit(True);
  Writeln('saved');
  Result := True;
end;
```

## Right

```pascal
function SaveOrder(ALineCount: Integer): Boolean;
begin
  if ALineCount = 0 then
    Exit(False);
  Writeln('saved');
  Result := True;
end;
```

## Delphi 5

Exit with a value came with Delphi 2009. Write `Result := False; Exit;`.
