---
rule: task-synchronize-deadlock
units: System.Classes, System.SysUtils, System.Threading, Vcl.Forms
scope: project
---

# task-synchronize-deadlock

The form waits for the task, and the task waits for the form's thread to run its Synchronize. Neither goes on.

## Wrong

```pascal
type
  TMainForm = class(TForm)
  private
    FError: string;
    procedure Log(const AText: string);
  public
    property LastError: string read FError;
    procedure Load;
  end;

procedure TMainForm.Log(const AText: string);
begin
  FError := AText;
end;

procedure TMainForm.Load;
var
  Task: ITask;
begin
  Task := TTask.Run(
    procedure
    begin
      try
        TThread.Synchronize(nil,
          procedure
          begin
            Caption := 'loading';
          end);
      except
        on E: Exception do
          Log(E.Message);
      end;
    end);
  Task.Wait;
end;
```

## Right

```pascal
type
  TMainForm = class(TForm)
  private
    FError: string;
    procedure Log(const AText: string);
  public
    property LastError: string read FError;
    procedure Load;
  end;

procedure TMainForm.Log(const AText: string);
begin
  FError := AText;
end;

procedure TMainForm.Load;
begin
  TTask.Run(
    procedure
    begin
      try
        TThread.Queue(nil,
          procedure
          begin
            Caption := 'loading';
          end);
      except
        on E: Exception do
          Log(E.Message);
      end;
    end);
end;
```
