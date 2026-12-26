---
rule: component-setter-without-invalidate
units: Vcl.Controls
also: trivial-accessor
---

# component-setter-without-invalidate

The property has the new value, but the screen shows the old one until another window covers the control by chance.

## Wrong

```pascal
type
  TBadge = class(TCustomControl)
  strict private
    FCount: Integer;
    procedure SetCount(AValue: Integer);
  protected
    procedure Paint; override;
  published
    property Count: Integer read FCount write SetCount default 0;
  end;

procedure TBadge.SetCount(AValue: Integer);
begin
  FCount := AValue;
end;

procedure TBadge.Paint;
begin
  if FCount > 0 then
    Canvas.Rectangle(ClientRect);
end;
```

## Right

```pascal
type
  TBadge = class(TCustomControl)
  strict private
    FCount: Integer;
    procedure SetCount(AValue: Integer);
  protected
    procedure Paint; override;
  published
    property Count: Integer read FCount write SetCount default 0;
  end;

procedure TBadge.SetCount(AValue: Integer);
begin
  if AValue = FCount then
    Exit;
  FCount := AValue;
  Invalidate;
end;

procedure TBadge.Paint;
begin
  if FCount > 0 then
    Canvas.Rectangle(ClientRect);
end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
