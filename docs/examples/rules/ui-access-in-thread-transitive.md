---
rule: ui-access-in-thread-transitive
units: System.Classes, System.IOUtils, System.SysUtils, Vcl.Forms
scope: project
library: yes
also: ui-access-in-thread-typed
---

# ui-access-in-thread-transitive

Only the main thread may touch a window. Here the thread does it through another method, so it does not show where the thread is written.

## Wrong

```pascal
type
  TCountThread = class(TThread)
  strict private
    FForm: TForm;
    procedure ShowDone;
  protected
    procedure Execute; override;
  public
    constructor Create(AForm: TForm);
  end;

procedure LogError(const AText: string);
begin
  TFile.AppendAllText(ChangeFileExt(ParamStr(0), '.log'), AText + sLineBreak, TEncoding.UTF8);
end;

constructor TCountThread.Create(AForm: TForm);
begin
  inherited Create(False);
  FForm := AForm;
end;

procedure TCountThread.ShowDone;
begin
  FForm.Caption := 'done';
end;

procedure TCountThread.Execute;
begin
  try
    Sleep(1000);
    ShowDone;
  except
    on E: Exception do
      LogError(E.Message);
  end;
end;
```

## Right

```pascal
type
  TCountThread = class(TThread)
  strict private
    FForm: TForm;
    procedure ShowDone;
  protected
    procedure Execute; override;
  public
    constructor Create(AForm: TForm);
  end;

procedure LogError(const AText: string);
begin
  TFile.AppendAllText(ChangeFileExt(ParamStr(0), '.log'), AText + sLineBreak, TEncoding.UTF8);
end;

constructor TCountThread.Create(AForm: TForm);
begin
  inherited Create(False);
  FForm := AForm;
end;

procedure TCountThread.ShowDone;
begin
  FForm.Caption := 'done';
end;

procedure TCountThread.Execute;
begin
  try
    Sleep(1000);
    Synchronize(ShowDone);
  except
    on E: Exception do
      LogError(E.Message);
  end;
end;
```
