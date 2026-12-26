---
rule: assign-override-unsafe-cast
units: System.Classes
---

# assign-override-unsafe-cast

Assign may be called with any persistent object. The hard cast reads the fields of a foreign object: garbage or an access violation. With inherited, the caller gets a clear error instead.

## Wrong

```pascal
type
  TPageSetup = class(TPersistent)
  strict private
    FTitle: string;
  public
    procedure Assign(Source: TPersistent); override;
  end;

procedure TPageSetup.Assign(Source: TPersistent);
begin
  FTitle := TPageSetup(Source).FTitle;
end;
```

## Right

```pascal
type
  TPageSetup = class(TPersistent)
  strict private
    FTitle: string;
  public
    procedure Assign(Source: TPersistent); override;
  end;

procedure TPageSetup.Assign(Source: TPersistent);
begin
  if Source is TPageSetup then
    FTitle := TPageSetup(Source).FTitle
  else
    inherited;
end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
