---
rule: waitfor-synchronize-deadlock
units: Winapi.Windows, System.Classes, System.SysUtils, Vcl.Forms
scope: project
---

# waitfor-synchronize-deadlock

WaitForSingleObject blocks the main thread, and the thread waits for the main thread to run its Synchronize. Neither goes on. TThread.WaitFor runs the Synchronize calls while it waits.

## Wrong

```pascal
type
  TWorker = class(TThread)
  private
    FState: string;
    procedure Report;
  protected
    procedure Execute; override;
  public
    property State: string read FState;
  end;

  TMainForm = class(TForm)
  private
    FWorker: TWorker;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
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
      FState := E.Message;
  end;
end;

constructor TMainForm.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FWorker := TWorker.Create(False);
end;

destructor TMainForm.Destroy;
begin
  WaitForSingleObject(FWorker.Handle, INFINITE);
  FWorker.Free;
  inherited;
end;
```

## Right

```pascal
type
  TWorker = class(TThread)
  private
    FState: string;
    procedure Report;
  protected
    procedure Execute; override;
  public
    property State: string read FState;
  end;

  TMainForm = class(TForm)
  private
    FWorker: TWorker;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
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
      FState := E.Message;
  end;
end;

constructor TMainForm.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FWorker := TWorker.Create(False);
end;

destructor TMainForm.Destroy;
begin
  FWorker.WaitFor;
  FWorker.Free;
  inherited;
end;
```
