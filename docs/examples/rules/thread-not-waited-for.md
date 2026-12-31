---
rule: thread-not-waited-for
units: Winapi.Windows, System.Classes, System.SysUtils, System.IOUtils, Vcl.Forms
---

# thread-not-waited-for

A program does not wait for its threads. When the main thread leaves the message loop, it finalizes every unit, gives the memory of the RTL back, and only then does Windows stop the other threads. A thread that is still at work uses lists and connections that are freed. One that was created a moment before takes its first step after the memory manager is gone: an access violation at the end of the program, on some machines only and seldom. `Free` of a TThread waits, and so do `WaitFor` and `WaitForSingleObject(Handle, INFINITE)`. A wait with a time limit that then lets go does not help.

## Wrong

```pascal
type
  TMailThread = class(TThread)
  protected
    procedure Execute; override;
  end;
  TMailForm = class(TForm)
    procedure SendClick(Sender: TObject);
  end;
procedure TMailThread.Execute;
begin
  try
    TFile.WriteAllText('mail.txt', 'Hello', TEncoding.UTF8);
  except
    on E: EInOutError do OutputDebugString(PChar(E.Message));
  end;
end;

procedure TMailForm.SendClick(Sender: TObject);
begin
  TMailThread.Create(False);
end;
```

## Right

```pascal
type
  TMailThread = class(TThread)
  protected
    procedure Execute; override;
  end;
  TMailForm = class(TForm)
    procedure SendClick(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FMail: TMailThread;
  end;
procedure TMailThread.Execute;
begin
  try
    TFile.WriteAllText('mail.txt', 'Hello', TEncoding.UTF8);
  except
    on E: EInOutError do OutputDebugString(PChar(E.Message));
  end;
end;

procedure TMailForm.SendClick(Sender: TObject);
begin
  FreeAndNil(FMail);
  FMail := TMailThread.Create(False);
end;

procedure TMailForm.FormDestroy(Sender: TObject);
begin
  FreeAndNil(FMail);
end;
```
