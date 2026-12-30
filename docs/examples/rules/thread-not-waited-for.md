---
rule: thread-not-waited-for
units: System.Classes, System.SysUtils, Vcl.Forms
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

procedure TMainForm.SendClick(Sender: TObject);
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

procedure TMainForm.SendClick(Sender: TObject);
begin
  FreeAndNil(FMail);
  FMail := TMailThread.Create(False);
end;

procedure TMainForm.FormDestroy(Sender: TObject);
begin
  FMail.Free;
end;
```
