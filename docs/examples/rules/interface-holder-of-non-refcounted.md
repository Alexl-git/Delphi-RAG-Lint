---
rule: interface-holder-of-non-refcounted
units: System.Classes
scope: project
---

# interface-holder-of-non-refcounted

A component is not reference counted. The interface does not keep it alive and points to freed memory after the owner is gone.

## Wrong

```pascal
type
  INamed = interface
    ['{2C8E5A10-7B34-4D9F-A1C6-5E02B9D4F7A8}']
  end;
  TWidget = class(TComponent, INamed)
  end;

procedure Run;
var
  Owner: TComponent;
  Named: INamed;
begin
  Owner := TComponent.Create(nil);
  try
    Named := TWidget.Create(Owner);
  finally
    Owner.Free;
  end;
  Writeln(Assigned(Named));
end;
```

## Right

```pascal
type
  INamed = interface
    ['{2C8E5A10-7B34-4D9F-A1C6-5E02B9D4F7A8}']
  end;
  TWidget = class(TComponent, INamed)
  end;

procedure Run;
var
  Owner: TComponent;
  Widget: TWidget;
begin
  Owner := TComponent.Create(nil);
  try
    Widget := TWidget.Create(Owner);
    Writeln(Widget.ComponentCount);
  finally
    Owner.Free;
  end;
end;
```
