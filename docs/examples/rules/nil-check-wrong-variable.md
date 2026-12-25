---
rule: nil-check-wrong-variable
units: System.Classes
---

# nil-check-wrong-variable

The test looks at the owner, not at the component that was just looked up. When nothing is found the next line fails.

## Wrong

```pascal
procedure Mark(AOwner: TComponent);
var
  Title: TComponent;
  Status: TComponent;
begin
  Title := AOwner.FindComponent('Title');
  if Title <> nil then
    Title.Tag := 1;
  Status := AOwner.FindComponent('Status');
  if Title <> nil then
    Status.Tag := 2;
end;
```

## Right

```pascal
procedure Mark(AOwner: TComponent);
var
  Title: TComponent;
  Status: TComponent;
begin
  Title := AOwner.FindComponent('Title');
  if Title <> nil then
    Title.Tag := 1;
  Status := AOwner.FindComponent('Status');
  if Status <> nil then
    Status.Tag := 2;
end;
```
