---
rule: thread-start-in-constructor
units: System.Classes, System.SysUtils
scope: project
---

# thread-start-in-constructor

Start inside a constructor lets Execute run while a descendant is still setting up its fields. A thread created with Create(False) starts by itself after construction.

## Wrong

```pascal
type
  TWorker = class(TThread)
  protected
    procedure Execute; override;
  public
    constructor Create;
  end;

constructor TWorker.Create;
begin
  inherited Create(True);
  Start;
end;

procedure TWorker.Execute;
begin
  try
    Writeln('working');
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

## Right

```pascal
type
  TWorker = class(TThread)
  protected
    procedure Execute; override;
  public
    constructor Create;
  end;

constructor TWorker.Create;
begin
  inherited Create(False);
end;

procedure TWorker.Execute;
begin
  try
    Writeln('working');
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```
