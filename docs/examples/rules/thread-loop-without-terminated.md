---
rule: thread-loop-without-terminated
units: System.Classes, System.SysUtils
---

# thread-loop-without-terminated

A loop that never looks at Terminated cannot be stopped by Terminate. The program hangs on exit when it waits for the thread.

## Wrong

```pascal
type
  TPoller = class(TThread)
  private
    FActive: Boolean;
  protected
    procedure Execute; override;
  public
    procedure Deactivate;
  end;

procedure TPoller.Deactivate;
begin
  FActive := False;
end;

procedure TPoller.Execute;
begin
  try
    while FActive do
      Sleep(100);
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

## Right

```pascal
type
  TPoller = class(TThread)
  private
    FActive: Boolean;
  protected
    procedure Execute; override;
  public
    procedure Deactivate;
  end;

procedure TPoller.Deactivate;
begin
  FActive := False;
end;

procedure TPoller.Execute;
begin
  try
    while FActive and not Terminated do
      Sleep(100);
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```
