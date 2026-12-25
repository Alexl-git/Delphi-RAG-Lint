---
rule: exception-escapes-thread
units: System.SysUtils, System.Classes
---

# exception-escapes-thread

An exception that leaves Execute ends the thread without a word. The export stops in the middle, and the program looks as if all went well.

## Wrong

```pascal
type
  TExportThread = class(TThread)
  protected
    procedure Execute; override;
  end;

procedure TExportThread.Execute;
begin
  RmDir('export');
end;
```

## Right

```pascal
type
  TExportThread = class(TThread)
  protected
    procedure Execute; override;
  end;

procedure TExportThread.Execute;
begin
  try
    RmDir('export');
  except
    on E: Exception do
      Writeln('Export failed: ' + E.Message);
  end;
end;
```
