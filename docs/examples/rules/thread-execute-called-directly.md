---
rule: thread-execute-called-directly
units: System.SysUtils, System.Classes
scope: project
---

# thread-execute-called-directly

Execute is an ordinary method: called directly it runs on the calling thread, and the window freezes until it is done. Start creates the thread and lets it call Execute.

## Wrong

```pascal
type
  TImportThread = class(TThread)
  protected
    procedure Execute; override;
  end;

procedure TImportThread.Execute;
begin
  try
    Sleep(1000);
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;

procedure RunImport(AImport: TImportThread);
begin
  AImport.Execute;
end;
```

## Right

```pascal
type
  TImportThread = class(TThread)
  protected
    procedure Execute; override;
  end;

procedure TImportThread.Execute;
begin
  try
    Sleep(1000);
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;

procedure RunImport(AImport: TImportThread);
begin
  AImport.Start;
end;
```

## Delphi 5

TThread has no Start there: create the thread suspended and call `Resume`.
