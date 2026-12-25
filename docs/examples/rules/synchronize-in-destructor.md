---
rule: synchronize-in-destructor
units: System.Classes, System.SysUtils
---

# synchronize-in-destructor

The main thread may be waiting in Free for this thread. Synchronize then waits for the main thread and both stop for ever.

## Wrong

```pascal
type
  TLoader = class(TThread)
  public
    destructor Destroy; override;
  end;

destructor TLoader.Destroy;
begin
  Synchronize(
    procedure
    begin
      Writeln('loader gone');
    end);
  inherited;
end;
```

## Right

```pascal
type
  TLoader = class(TThread)
  public
    destructor Destroy; override;
  end;

destructor TLoader.Destroy;
begin
  TThread.Queue(nil,
    procedure
    begin
      Writeln('loader gone');
    end);
  inherited;
end;
```

## Delphi 5

TThread.Queue and anonymous methods are not there. Post a message to the main window with PostMessage; it does not wait.
