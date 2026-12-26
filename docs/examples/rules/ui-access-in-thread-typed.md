---
rule: ui-access-in-thread-typed
units: Winapi.Windows, System.Classes, System.SysUtils, Vcl.Forms
scope: project
library: yes
---

# ui-access-in-thread-typed

The task runs in another thread, and only the main thread may touch a form. It works most of the time, and then a window hangs or stays half painted.

## Wrong

```pascal
type
  TStatusForm = class(TForm)
  public
    procedure ShowState(const AText: string);
  end;

procedure TStatusForm.ShowState(const AText: string);
begin
  Caption := AText;
end;

procedure Log(const AText: string);
begin
  OutputDebugString(PChar(AText));
end;

procedure StartImport(AForm: TStatusForm);
begin
  TThread.CreateAnonymousThread(
    procedure
    begin
      try
        AForm.ShowState('done');
      except
        on E: Exception do
          Log(E.Message);
      end;
    end).Start;
end;
```

## Right

```pascal
type
  TStatusForm = class(TForm)
  public
    procedure ShowState(const AText: string);
  end;

procedure TStatusForm.ShowState(const AText: string);
begin
  Caption := AText;
end;

procedure Log(const AText: string);
begin
  OutputDebugString(PChar(AText));
end;

procedure StartImport(AForm: TStatusForm);
begin
  TThread.CreateAnonymousThread(
    procedure
    begin
      try
        TThread.Queue(nil,
          procedure
          begin
            AForm.ShowState('done');
          end);
      except
        on E: Exception do
          Log(E.Message);
      end;
    end).Start;
end;
```

## Delphi 5

In older versions write a class that descends from TThread and put the work into its Execute. TThread.Queue is not there; the thread calls Synchronize with a method that has no parameters. Anonymous methods came with Delphi 2009. In older versions pass a method: `type TWork = procedure of object`.
