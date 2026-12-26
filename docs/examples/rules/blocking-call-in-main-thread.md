---
rule: blocking-call-in-main-thread
---

# blocking-call-in-main-thread

WaitFor stops the thread that draws the window. The program shows "not responding" until the worker is done, so the worker might as well not exist. Let the thread report when it ends.

## Wrong

```pascal
unit MainForms;

interface

uses
  System.Classes, Vcl.Forms;

type
  TMainForm = class(TForm)
  public
    procedure RunJob(AJob: TThread);
  end;

implementation

{$R *.dfm}

procedure TMainForm.RunJob(AJob: TThread);
begin
  AJob.Start;
  AJob.WaitFor;
  Caption := 'Done';
end;

end.
```

```dfm
object MainForm: TMainForm
  Caption = 'Jobs'
end
```

## Right

```pascal
unit MainForms;

interface

uses
  System.Classes, Vcl.Forms;

type
  TMainForm = class(TForm)
  strict private
    procedure JobDone(Sender: TObject);
  public
    procedure RunJob(AJob: TThread);
  end;

implementation

{$R *.dfm}

procedure TMainForm.RunJob(AJob: TThread);
begin
  AJob.OnTerminate := JobDone;
  AJob.Start;
end;

procedure TMainForm.JobDone(Sender: TObject);
begin
  Caption := 'Done';
end;

end.
```

```dfm
object MainForm: TMainForm
  Caption = 'Jobs'
end
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
