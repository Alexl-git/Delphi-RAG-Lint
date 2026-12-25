---
rule: thread-unsafe-increment
units: System.Classes, System.SysUtils, System.SyncObjs
---

# thread-unsafe-increment

Inc is a read and a write. Two threads can read the same old value, and one count is lost.

## Wrong

```pascal
type
  TCounterThread = class(TThread)
  private
    class var FTotal: Integer;
  protected
    procedure Execute; override;
  end;

procedure TCounterThread.Execute;
begin
  try
    Inc(FTotal);
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

## Right

```pascal
type
  TCounterThread = class(TThread)
  private
    class var FTotal: Integer;
  protected
    procedure Execute; override;
  end;

procedure TCounterThread.Execute;
begin
  try
    TInterlocked.Increment(FTotal);
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

## Delphi 5

Delphi 5 has no TInterlocked; use InterlockedIncrement from the unit Windows.
