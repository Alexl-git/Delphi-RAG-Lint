---
rule: quit-from-thread
units: System.SysUtils, System.Classes, System.Threading, Winapi.Windows
scope: project
---

# quit-from-thread

PostQuitMessage ends the message loop of the calling thread only. Called in a task, the application keeps running.

## Wrong

```pascal
procedure StopLater(const AOnError: TProc<string>);
begin
  TTask.Run(
    procedure
    begin
      try
        PostQuitMessage(0);
      except
        on E: Exception do
          AOnError(E.Message);
      end;
    end);
end;
```

## Right

```pascal
procedure StopLater(const AOnError: TProc<string>);
begin
  TTask.Run(
    procedure
    begin
      try
        TThread.Queue(nil,
          procedure
          begin
            PostQuitMessage(0);
          end);
      except
        on E: Exception do
          AOnError(E.Message);
      end;
    end);
end;
```

## Delphi 5

In older versions write a class that descends from TThread and put the work into its Execute. TThread.Queue is not there; the thread calls Synchronize with a method that has no parameters. Anonymous methods came with Delphi 2009. In older versions pass a method: `type TWork = procedure of object`.
