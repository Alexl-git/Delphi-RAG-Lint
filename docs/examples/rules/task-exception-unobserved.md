---
rule: task-exception-unobserved
units: System.Threading, System.SysUtils
---

# task-exception-unobserved

An exception in a task that nobody waits for disappears. The work is not done and no message appears.

## Wrong

```pascal
type
  TExporter = class
  private
    procedure Work;
  public
    procedure Start;
  end;

procedure TExporter.Work;
begin
  raise EInOutError.Create('disk full');
end;

procedure TExporter.Start;
begin
  TTask.Run(Work);
end;
```

## Right

```pascal
type
  TExporter = class
  private
    procedure Work;
  public
    procedure Start;
  end;

procedure TExporter.Work;
begin
  try
    raise EInOutError.Create('disk full');
  except
    on E: Exception do
      Writeln('export failed: ' + E.Message);
  end;
end;

procedure TExporter.Start;
begin
  TTask.Run(Work);
end;
```

## Delphi 5

Delphi XE7 brought TTask; before that use a TThread and catch in Execute.
