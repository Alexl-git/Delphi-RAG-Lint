---
rule: nil-returning-call-dereferenced
units: System.Classes
---

# nil-returning-call-dereferenced

FindComponent returns nil when there is no such component. The member access then raises an access violation.

## Wrong

```pascal
procedure Mark(AOwner: TComponent);
begin
  AOwner.FindComponent('Status').Tag := 1;
end;
```

## Right

```pascal
procedure Mark(AOwner: TComponent);
var
  Status: TComponent;
begin
  Status := AOwner.FindComponent('Status');
  if Status <> nil then
    Status.Tag := 1;
end;
```
