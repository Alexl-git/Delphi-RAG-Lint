---
rule: missing-inherited-call
units: System.Classes
---

# missing-inherited-call

The hook of the base class does its own work, for example fixing up references after loading. Without inherited it is lost.

## Wrong

```pascal
type
  TPanelModel = class(TComponent)
  protected
    procedure Loaded; override;
  end;

procedure TPanelModel.Loaded;
begin
  Tag := 1;
end;
```

## Right

```pascal
type
  TPanelModel = class(TComponent)
  protected
    procedure Loaded; override;
  end;

procedure TPanelModel.Loaded;
begin
  inherited;
  Tag := 1;
end;
```
