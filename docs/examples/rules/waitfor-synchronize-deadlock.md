---
rule: waitfor-synchronize-deadlock
units: System.Classes, System.SysUtils, Vcl.Forms
scope: project
---

# waitfor-synchronize-deadlock

WaitFor blocks the main thread, and the thread waits for the main thread to run its Synchronize. Neither goes on.

## Wrong

```pascal
type
  TWorker = class(TThread)
  private
    FState: string;
    procedure Log(const AText: string);
    procedure Report;
  public
    property State: string read FState;
  protected
    procedure Execute; override;
  end;

  TMainForm = class(TForm)
    procedure StopWorker(AWorker: TWorker);
  end;

procedure TWorker.Log(const AText: string);
begin
  FState := AText;
end;

procedure TWorker.Report;
begin
  FState := 'done';
end;

procedure TWorker.Execute;
begin
  try
    Synchronize(Report);
  except
    on E: Exception do
      Log(E.Message);
  end;
end;

procedure TMainForm.StopWorker(AWorker: TWorker);
begin
  AWorker.WaitFor;
end;
```

## Right

```pascal
type
  TWorker = class(TThread)
  private
    FState: string;
    procedure Log(const AText: string);
    procedure Report;
  public
    property State: string read FState;
  protected
    procedure Execute; override;
  end;

  TMainForm = class(TForm)
    procedure StopWorker(AWorker: TWorker);
  end;

procedure TWorker.Log(const AText: string);
begin
  FState := AText;
end;

procedure TWorker.Report;
begin
  FState := 'done';
end;

procedure TWorker.Execute;
begin
  try
    Queue(Report);
  except
    on E: Exception do
      Log(E.Message);
  end;
end;

procedure TMainForm.StopWorker(AWorker: TWorker);
begin
  AWorker.WaitFor;
end;
```
