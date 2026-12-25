---
rule: nil-comparison
---

# nil-comparison

Assigned says what is meant and also works for method pointers, where a comparison with nil does not.

## Wrong

```pascal
procedure Show(AObject: TObject);
begin
  if AObject <> nil then
    Writeln(AObject.ClassName);
end;
```

## Right

```pascal
procedure Show(AObject: TObject);
begin
  if Assigned(AObject) then
    Writeln(AObject.ClassName);
end;
```
