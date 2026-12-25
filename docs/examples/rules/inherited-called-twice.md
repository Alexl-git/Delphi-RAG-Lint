---
rule: inherited-called-twice
---

# inherited-called-twice

The base method runs twice. What it adds, sends or counts is then done twice.

## Wrong

```pascal
type
  TBase = class
  protected
    FSaves: Integer;
  public
    procedure Save; virtual;
  end;

  TOrder = class(TBase)
  protected
    FDirty: Boolean;
  public
    procedure Save; override;
  end;

procedure TBase.Save;
begin
  Inc(FSaves);
end;

procedure TOrder.Save;
begin
  inherited Save;
  FDirty := False;
  inherited Save;
end;
```

## Right

```pascal
type
  TBase = class
  protected
    FSaves: Integer;
  public
    procedure Save; virtual;
  end;

  TOrder = class(TBase)
  protected
    FDirty: Boolean;
  public
    procedure Save; override;
  end;

procedure TBase.Save;
begin
  Inc(FSaves);
end;

procedure TOrder.Save;
begin
  inherited Save;
  FDirty := False;
end;
```
