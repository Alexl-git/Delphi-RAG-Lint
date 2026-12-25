---
rule: monitor-wait-not-in-loop
units: Winapi.Windows
---

# monitor-wait-not-in-loop

A wait can end without the awaited event, after a timeout or a spurious wake-up. The condition has to be tested again.

## Wrong

```pascal
type
  TQueue = class
  private
    FCount: Integer;
  public
    procedure Clear;
    procedure WaitForItem;
  end;

procedure TQueue.Clear;
begin
  FCount := 0;
end;

procedure TQueue.WaitForItem;
begin
  TMonitor.Enter(Self);
  try
    if FCount = 0 then
      TMonitor.Wait(Self, INFINITE);
  finally
    TMonitor.Exit(Self);
  end;
end;
```

## Right

```pascal
type
  TQueue = class
  private
    FCount: Integer;
  public
    procedure Clear;
    procedure WaitForItem;
  end;

procedure TQueue.Clear;
begin
  FCount := 0;
end;

procedure TQueue.WaitForItem;
begin
  TMonitor.Enter(Self);
  try
    while FCount = 0 do
      TMonitor.Wait(Self, INFINITE);
  finally
    TMonitor.Exit(Self);
  end;
end;
```
