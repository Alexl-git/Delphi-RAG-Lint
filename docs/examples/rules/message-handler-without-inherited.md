---
rule: message-handler-without-inherited
units: Winapi.Messages, Vcl.Controls
---

# message-handler-without-inherited

The handler replaces the work of the base class. The control then no longer does what it did with the message before.

## Wrong

```pascal
type
  TBadge = class(TCustomControl)
  protected
    procedure WMSize(var AMessage: TWMSize); message WM_SIZE;
  end;

procedure TBadge.WMSize(var AMessage: TWMSize);
begin
  Invalidate;
end;
```

## Right

```pascal
type
  TBadge = class(TCustomControl)
  protected
    procedure WMSize(var AMessage: TWMSize); message WM_SIZE;
  end;

procedure TBadge.WMSize(var AMessage: TWMSize);
begin
  inherited;
  Invalidate;
end;
```
